
create table if not exists private.core_user_warnings(
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.core_profiles(id) on delete cascade,
 issued_by uuid not null references public.core_profiles(id),
 reason text not null check(length(trim(reason)) between 2 and 1000),
 created_at timestamptz not null default now()
);
create index if not exists core_user_warnings_user_idx on private.core_user_warnings(user_id,created_at desc);
create table if not exists private.core_blocked_contacts(
 id uuid primary key default gen_random_uuid(),
 phone_e164 text not null unique check(phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
 reason text not null check(length(trim(reason)) between 2 and 500),
 created_by uuid not null references public.core_profiles(id),
 created_at timestamptz not null default now(),
 removed_at timestamptz,
 removed_by uuid references public.core_profiles(id)
);
create table if not exists private.core_volunteer_hours(
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.core_profiles(id),
 activity_date date not null,
 hours numeric(5,2) not null check(hours>=0.5 and hours<=12),
 activity text not null check(length(trim(activity)) between 2 and 500),
 status text not null default 'PENDING' check(status in ('PENDING','APPROVED','REJECTED')),
 created_by uuid not null references public.core_profiles(id),
 reviewed_by uuid references public.core_profiles(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists core_volunteer_hours_status_idx on private.core_volunteer_hours(status,activity_date desc);
create table if not exists private.core_platform_settings(
 id text primary key default 'global' check(id='global'),
 mission text not null default '',
 contact text not null default '',
 impact text not null default '',
 blocked_words text not null default '',
 updated_by uuid references public.core_profiles(id),
 updated_at timestamptz not null default now()
);
alter table private.core_user_warnings enable row level security;
alter table private.core_blocked_contacts enable row level security;
alter table private.core_volunteer_hours enable row level security;
alter table private.core_platform_settings enable row level security;
revoke all on table private.core_user_warnings,private.core_blocked_contacts,private.core_volunteer_hours,private.core_platform_settings from public,anon,authenticated;

create or replace function private.core_record_admin_audit(p_action text,p_target_type text,p_target_id text,p_details jsonb default '{}'::jsonb)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare v_actor uuid:=auth.uid(); v_id uuid:=gen_random_uuid(); v_now timestamptz:=now();
begin
  insert into public.audit_log(id,legacy_id,legacy_payload,legacy_created_at,imported_at,updated_at)
  values(v_id,v_id::text,jsonb_build_object(
    'action',p_action,'target_type',p_target_type,'target_id',p_target_id,
    'actor_user_id',v_actor::text,'created_at',v_now::text,'details_json',coalesce(p_details,'{}'::jsonb)::text
  ),v_now,v_now,v_now);
end;
$function$;
revoke all on function private.core_record_admin_audit(text,text,text,jsonb) from public,anon,authenticated;

create or replace function public.core_admin_warn_user(p_user uuid,p_reason text)
returns jsonb language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare v_actor uuid:=auth.uid(); v_email text; v_role text; v_count integer;
begin
 if v_actor is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 if length(trim(coalesce(p_reason,'')))<2 or length(p_reason)>1000 then raise exception 'Motif invalide'; end if;
 select email,platform_role into v_email,v_role from public.core_profiles where id=p_user and account_status='ACTIVE';
 if not found then raise exception 'Compte actif introuvable'; end if;
 if v_role='ADMIN' or exists(select 1 from private.core_admin_bootstrap_allowlist a where lower(a.email)=lower(v_email)) then raise exception 'Un administrateur protégé ne peut pas recevoir cet avertissement'; end if;
 insert into private.core_user_warnings(user_id,issued_by,reason) values(p_user,v_actor,trim(p_reason));
 select count(*) into v_count from private.core_user_warnings where user_id=p_user;
 if v_count>=3 then update public.core_profiles set account_status='SUSPENDED',updated_at=now() where id=p_user and platform_role='MEMBER'; end if;
 perform private.core_record_admin_audit('WARN_USER','Users',p_user::text,jsonb_build_object('reason',trim(p_reason),'count',v_count));
 return jsonb_build_object('count',v_count,'suspended',v_count>=3);
end;
$function$;

create or replace function public.core_admin_list_blocked_contacts()
returns jsonb language plpgsql stable security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
begin
 if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',id,'phone',phone_e164,'reason',reason,'createdAt',created_at) order by created_at desc)
   from private.core_blocked_contacts where removed_at is null),'[]'::jsonb);
end;
$function$;

create or replace function public.core_admin_block_contact(p_phone text,p_reason text)
returns uuid language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare v_actor uuid:=auth.uid(); v_id uuid;
begin
 if v_actor is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 if coalesce(trim(p_phone),'') !~ '^\+[1-9][0-9]{7,14}$' or length(trim(coalesce(p_reason,'')))<2 or length(p_reason)>500 then raise exception 'Téléphone international ou motif invalide'; end if;
 insert into private.core_blocked_contacts(phone_e164,reason,created_by)
 values(trim(p_phone),trim(p_reason),v_actor)
 on conflict(phone_e164) do update set reason=excluded.reason,created_by=excluded.created_by,created_at=now(),removed_at=null,removed_by=null
 returning id into v_id;
 perform private.core_record_admin_audit('BLOCK_CONTACT','Phone',trim(p_phone),jsonb_build_object('reason',trim(p_reason)));
 return v_id;
end;
$function$;

create or replace function public.core_admin_unblock_contact(p_contact uuid)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare v_phone text;
begin
 if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 update private.core_blocked_contacts set removed_at=now(),removed_by=auth.uid()
 where id=p_contact and removed_at is null returning phone_e164 into v_phone;
 if not found then raise exception 'Numéro introuvable ou déjà débloqué'; end if;
 perform private.core_record_admin_audit('UNBLOCK_CONTACT','Phone',v_phone,'{}'::jsonb);
end;
$function$;

create or replace function public.core_admin_list_volunteer_hours()
returns jsonb language plpgsql stable security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
begin
 if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',h.id,'name',coalesce(p.display_name,p.email,'Membre'),'date',h.activity_date::text,'hours',h.hours,'activity',h.activity,'status',h.status) order by h.activity_date desc)
   from private.core_volunteer_hours h join public.core_profiles p on p.id=h.user_id where h.status='PENDING'),'[]'::jsonb);
end;
$function$;

create or replace function public.core_admin_log_hours(p_user uuid,p_date date,p_hours numeric,p_activity text)
returns uuid language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare v_actor uuid:=auth.uid(); v_id uuid;
begin
 if v_actor is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 if not exists(select 1 from public.core_profiles where id=p_user and account_status='ACTIVE') then raise exception 'Membre actif introuvable'; end if;
 if p_date is null or p_hours<0.5 or p_hours>12 or length(trim(coalesce(p_activity,'')))<2 or length(p_activity)>500 then raise exception 'Informations d’heures invalides'; end if;
 insert into private.core_volunteer_hours(user_id,activity_date,hours,activity,status,created_by,reviewed_by)
 values(p_user,p_date,p_hours,trim(p_activity),'APPROVED',v_actor,v_actor) returning id into v_id;
 perform private.core_record_admin_audit('ADMIN_LOG_HOURS','VolunteerHours',v_id::text,jsonb_build_object('user_id',p_user,'hours',p_hours));
 return v_id;
end;
$function$;

create or replace function public.core_admin_review_hours(p_hours uuid,p_approve boolean)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare v_user uuid; v_status text:=case when p_approve then 'APPROVED' else 'REJECTED' end;
begin
 if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 update private.core_volunteer_hours set status=v_status,reviewed_by=auth.uid(),updated_at=now()
 where id=p_hours and status='PENDING' returning user_id into v_user;
 if not found then raise exception 'Heures introuvables ou déjà traitées'; end if;
 perform private.core_record_admin_audit('REVIEW_HOURS','VolunteerHours',p_hours::text,jsonb_build_object('status',v_status,'user_id',v_user));
end;
$function$;

create or replace function public.core_admin_get_settings()
returns jsonb language plpgsql stable security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare s private.core_platform_settings%rowtype;
begin
 if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 select * into s from private.core_platform_settings where id='global';
 return jsonb_build_object('unavailable',false,'mission',coalesce(s.mission,''),'contact',coalesce(s.contact,''),'impact',coalesce(s.impact,''),'blockedWords',coalesce(s.blocked_words,''));
end;
$function$;

create or replace function public.core_admin_save_settings(p_mission text,p_contact text,p_impact text,p_blocked_words text)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
begin
 if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 if length(coalesce(p_mission,''))>1000 or length(coalesce(p_contact,''))>200 or length(coalesce(p_impact,''))>2000 or length(coalesce(p_blocked_words,''))>1000 then raise exception 'Paramètres trop longs'; end if;
 insert into private.core_platform_settings(id,mission,contact,impact,blocked_words,updated_by,updated_at)
 values('global',coalesce(p_mission,''),coalesce(p_contact,''),coalesce(p_impact,''),coalesce(p_blocked_words,''),auth.uid(),now())
 on conflict(id) do update set mission=excluded.mission,contact=excluded.contact,impact=excluded.impact,
   blocked_words=excluded.blocked_words,updated_by=excluded.updated_by,updated_at=now();
 perform private.core_record_admin_audit('SAVE_SITE_SETTINGS','Settings','global','{}'::jsonb);
end;
$function$;

create or replace function public.core_admin_remove_avatar(p_user uuid)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
begin
 if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
 update public.core_profiles set avatar_storage_path=null,legacy_avatar_file_id=null,updated_at=now() where id=p_user;
 if not found then raise exception 'Profil introuvable'; end if;
 perform private.core_record_admin_audit('REMOVE_AVATAR','Users',p_user::text,'{}'::jsonb);
end;
$function$;

revoke all on function public.core_admin_warn_user(uuid,text) from public,anon;
grant execute on function public.core_admin_warn_user(uuid,text) to authenticated;
revoke all on function public.core_admin_list_blocked_contacts() from public,anon;
grant execute on function public.core_admin_list_blocked_contacts() to authenticated;
revoke all on function public.core_admin_block_contact(text,text) from public,anon;
grant execute on function public.core_admin_block_contact(text,text) to authenticated;
revoke all on function public.core_admin_unblock_contact(uuid) from public,anon;
grant execute on function public.core_admin_unblock_contact(uuid) to authenticated;
revoke all on function public.core_admin_list_volunteer_hours() from public,anon;
grant execute on function public.core_admin_list_volunteer_hours() to authenticated;
revoke all on function public.core_admin_log_hours(uuid,date,numeric,text) from public,anon;
grant execute on function public.core_admin_log_hours(uuid,date,numeric,text) to authenticated;
revoke all on function public.core_admin_review_hours(uuid,boolean) from public,anon;
grant execute on function public.core_admin_review_hours(uuid,boolean) to authenticated;
revoke all on function public.core_admin_get_settings() from public,anon;
grant execute on function public.core_admin_get_settings() to authenticated;
revoke all on function public.core_admin_save_settings(text,text,text,text) from public,anon;
grant execute on function public.core_admin_save_settings(text,text,text,text) to authenticated;
revoke all on function public.core_admin_remove_avatar(uuid) from public,anon;
grant execute on function public.core_admin_remove_avatar(uuid) to authenticated;
