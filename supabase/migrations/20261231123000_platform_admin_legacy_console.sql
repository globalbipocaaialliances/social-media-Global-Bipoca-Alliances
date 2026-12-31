
create or replace function public.core_admin_get_legacy_admin_data()
returns jsonb language plpgsql stable security definer
set search_path to 'pg_catalog','public','auth'
as $function$
declare v_reports jsonb; v_messages jsonb; v_audit jsonb;
begin
  if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',r.id,
    'author',coalesce(p.display_name,p.email,r.legacy_payload->>'reported_by','Membre'),
    'message',coalesce(r.legacy_payload->>'message',r.legacy_payload->>'description',r.legacy_payload->>'reason',''),
    'reason',coalesce(r.legacy_payload->>'reason',''),
    'status',coalesce(r.legacy_payload->>'status','OPEN'),
    'at',coalesce(r.legacy_payload->>'created_at',r.legacy_created_at::text)
  ) order by coalesce(r.legacy_created_at,r.imported_at) desc),'[]'::jsonb)
  into v_reports
  from public.reports r
  left join public.core_profiles p on p.legacy_user_id=r.legacy_payload->>'reported_by';

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',m.id,
    'from',coalesce(p.display_name,p.email,m.legacy_payload->>'user_id','Membre'),
    'subject',coalesce(m.legacy_payload->>'subject',''),
    'body',coalesce(m.legacy_payload->>'body',''),
    'reply',coalesce(m.legacy_payload->>'reply',''),
    'status',coalesce(m.legacy_payload->>'status','OPEN'),
    'at',coalesce(m.legacy_payload->>'created_at',m.legacy_created_at::text)
  ) order by coalesce(m.legacy_created_at,m.imported_at) desc),'[]'::jsonb)
  into v_messages
  from public.admin_messages m
  left join public.core_profiles p on p.legacy_user_id=m.legacy_payload->>'user_id';

  select coalesce(jsonb_agg(jsonb_build_object(
    'actor',coalesce(p.display_name,p.email,a.legacy_payload->>'actor_user_id','Système'),
    'action',coalesce(a.legacy_payload->>'action','ACTION'),
    'at',coalesce(a.legacy_payload->>'created_at',a.legacy_created_at::text),
    'targetType',coalesce(a.legacy_payload->>'target_type',''),
    'targetId',coalesce(a.legacy_payload->>'target_id','')
  ) order by coalesce(a.legacy_created_at,a.imported_at) desc),'[]'::jsonb)
  into v_audit
  from (
    select id,legacy_payload,legacy_created_at,imported_at
    from public.audit_log
    order by coalesce(legacy_created_at,imported_at) desc
    limit 100
  ) a
  left join public.core_profiles p on p.legacy_user_id=a.legacy_payload->>'actor_user_id';

  return jsonb_build_object('reports',v_reports,'adminMessages',v_messages,'auditLog',v_audit);
end;
$function$;

create or replace function public.core_admin_review_legacy_report(p_report uuid,p_hidden boolean)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','auth'
as $function$
begin
  if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
  update public.reports
  set legacy_payload=jsonb_set(coalesce(legacy_payload,'{}'::jsonb),'{status}',to_jsonb(case when p_hidden then 'HIDDEN' else 'OPEN' end),true),
      updated_at=now()
  where id=p_report;
  if not found then raise exception 'Signalement introuvable'; end if;
end;
$function$;

create or replace function public.core_admin_reply_legacy_message(p_message uuid,p_reply text)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','auth'
as $function$
begin
  if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
  if length(trim(coalesce(p_reply,'')))<1 or length(p_reply)>4000 then raise exception 'Réponse invalide'; end if;
  update public.admin_messages
  set legacy_payload=jsonb_set(
      jsonb_set(
        jsonb_set(coalesce(legacy_payload,'{}'::jsonb),'{reply}',to_jsonb(trim(p_reply)),true),
        '{status}',to_jsonb('ANSWERED'::text),true),
      '{replied_at}',to_jsonb(now()::text),true),
      updated_at=now()
  where id=p_message;
  if not found then raise exception 'Message introuvable'; end if;
end;
$function$;

create or replace function public.core_admin_create_announcement(p_title text,p_body text,p_public boolean default true)
returns uuid language plpgsql security definer
set search_path to 'pg_catalog','public','auth'
as $function$
declare v_id uuid:=gen_random_uuid(); v_now timestamptz:=now();
begin
  if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
  if length(trim(coalesce(p_title,'')))<2 or length(p_title)>120 or length(trim(coalesce(p_body,'')))<2 or length(p_body)>2000 then
    raise exception 'Titre ou contenu invalide';
  end if;
  insert into public.announcements(id,legacy_id,legacy_payload,legacy_created_at,imported_at,updated_at)
  values(v_id,v_id::text,jsonb_build_object(
    'announcement_id',v_id,'title',trim(p_title),'body',trim(p_body),'public',coalesce(p_public,true),
    'status','ACTIVE','created_at',v_now::text,'created_by',auth.uid()::text
  ),v_now,v_now,v_now);
  return v_id;
end;
$function$;

create or replace function public.core_admin_delete_announcement(p_announcement uuid)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','auth'
as $function$
begin
  if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
  update public.announcements
  set legacy_payload=jsonb_set(coalesce(legacy_payload,'{}'::jsonb),'{status}',to_jsonb('REMOVED'::text),true),
      updated_at=now()
  where id=p_announcement;
  if not found then raise exception 'Annonce introuvable'; end if;
end;
$function$;

create or replace function public.core_list_public_announcements()
returns jsonb language sql stable security definer
set search_path to 'pg_catalog','public'
as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',a.id,'title',coalesce(a.legacy_payload->>'title',''),
    'body',coalesce(a.legacy_payload->>'body',''),
    'public',coalesce((a.legacy_payload->>'public')::boolean,false),
    'status',coalesce(a.legacy_payload->>'status','ACTIVE'),
    'created_at',coalesce(a.legacy_payload->>'created_at',a.legacy_created_at::text)
  ) order by coalesce(a.legacy_created_at,a.imported_at) desc),'[]'::jsonb)
  from public.announcements a
  where coalesce(a.legacy_payload->>'status','ACTIVE')='ACTIVE'
    and coalesce((a.legacy_payload->>'public')::boolean,false)=true;
$function$;

revoke all on function public.core_admin_get_legacy_admin_data() from public,anon;
grant execute on function public.core_admin_get_legacy_admin_data() to authenticated;
revoke all on function public.core_admin_review_legacy_report(uuid,boolean) from public,anon;
grant execute on function public.core_admin_review_legacy_report(uuid,boolean) to authenticated;
revoke all on function public.core_admin_reply_legacy_message(uuid,text) from public,anon;
grant execute on function public.core_admin_reply_legacy_message(uuid,text) to authenticated;
revoke all on function public.core_admin_create_announcement(text,text,boolean) from public,anon;
grant execute on function public.core_admin_create_announcement(text,text,boolean) to authenticated;
revoke all on function public.core_admin_delete_announcement(uuid) from public,anon;
grant execute on function public.core_admin_delete_announcement(uuid) to authenticated;
revoke all on function public.core_list_public_announcements() from public;
grant execute on function public.core_list_public_announcements() to anon,authenticated;
