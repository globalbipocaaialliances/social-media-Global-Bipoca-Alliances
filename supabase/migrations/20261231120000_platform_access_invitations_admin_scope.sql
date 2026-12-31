-- Personal platform invitations: 24-hour expiry, one-time redemption, bound to email and E.164 phone.
-- Also grants platform admins read/write access to all group spaces without creating memberships.
create table if not exists private.core_access_invitations (
  id uuid primary key default gen_random_uuid(),
  email text not null,
  phone_e164 text not null,
  token_hash text not null unique,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  redeemed_at timestamptz,
  redeemed_by uuid references auth.users(id) on delete set null,
  revoked_at timestamptz,
  constraint core_access_invites_email_format check (email = lower(email) and email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'),
  constraint core_access_invites_phone_format check (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  constraint core_access_invites_token_hash_format check (token_hash ~ '^[0-9a-f]{64}$'),
  constraint core_access_invites_expiry check (expires_at > created_at)
);
create index if not exists core_access_invites_email_idx on private.core_access_invitations(email, expires_at desc);
create index if not exists core_access_invites_pending_idx on private.core_access_invitations(expires_at) where redeemed_at is null and revoked_at is null;
alter table private.core_access_invitations enable row level security;
revoke all on table private.core_access_invitations from public, anon, authenticated;

create or replace function public.core_can_start_email_verification(p_email text,p_phone_e164 text default null,p_token_hash text default null)
returns boolean language sql stable security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
  select case
    when p_email is null or lower(trim(p_email)) !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then false
    else exists (select 1 from auth.users u where lower(u.email)=lower(trim(p_email)) and u.deleted_at is null)
      or exists (select 1 from public.users u where lower(coalesce(u.legacy_payload->>'google_email',u.legacy_payload->>'email',''))=lower(trim(p_email)))
      or exists (select 1 from private.core_admin_bootstrap_allowlist a where lower(a.email)=lower(trim(p_email)))
      or exists (select 1 from private.core_access_invitations i
        where i.email=lower(trim(p_email)) and i.phone_e164=coalesce(trim(p_phone_e164),'')
          and i.token_hash=coalesce(p_token_hash,'') and i.redeemed_at is null and i.revoked_at is null and i.expires_at>now())
  end;
$function$;

create or replace function public.core_create_access_invitation(p_email text,p_phone_e164 text,p_token_hash text)
returns jsonb language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare v_actor uuid:=auth.uid(); v_email text:=lower(trim(coalesce(p_email,''))); v_phone text:=trim(coalesce(p_phone_e164,'')); v_id uuid; v_expires timestamptz;
begin
  if v_actor is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
  if v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' or v_phone !~ '^\+[1-9][0-9]{7,14}$' or coalesce(p_token_hash,'') !~ '^[0-9a-f]{64}$' then
    raise exception 'Adresse e-mail, téléphone international ou jeton invalide';
  end if;
  if exists(select 1 from public.core_profiles p where lower(p.email)=v_email) then raise exception 'Cette adresse possède déjà un profil sur la plateforme'; end if;
  update private.core_access_invitations set revoked_at=now() where email=v_email and redeemed_at is null and revoked_at is null;
  v_expires:=now()+interval '24 hours';
  insert into private.core_access_invitations(email,phone_e164,token_hash,created_by,expires_at)
  values(v_email,v_phone,p_token_hash,v_actor,v_expires) returning id into v_id;
  return jsonb_build_object('id',v_id,'expiresAt',v_expires);
end;
$function$;

create or replace function public.core_list_access_invitations()
returns jsonb language plpgsql stable security definer
set search_path to 'pg_catalog','public','private'
as $function$
begin
  if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
    'id',i.id,'email',i.email,'phone',i.phone_e164,'createdAt',i.created_at,'expiresAt',i.expires_at,
    'redeemedAt',i.redeemed_at,'revokedAt',i.revoked_at,
    'status',case when i.redeemed_at is not null then 'USED' when i.revoked_at is not null then 'REVOKED' when i.expires_at<=now() then 'EXPIRED' else 'ACTIVE' end
  ) order by i.created_at desc) from private.core_access_invitations i),'[]'::jsonb);
end;
$function$;

create or replace function public.core_revoke_access_invitation(p_invitation uuid)
returns void language plpgsql security definer
set search_path to 'pg_catalog','public','private'
as $function$
begin
  if auth.uid() is null or not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur actif'; end if;
  update private.core_access_invitations set revoked_at=now() where id=p_invitation and redeemed_at is null and revoked_at is null;
  if not found then raise exception 'Invitation introuvable, déjà utilisée ou déjà révoquée'; end if;
end;
$function$;

-- Registration preserves historical profile linking and the existing admin allowlist.
-- A new member must redeem a matching, unexpired invite with the same verified email and phone.
create or replace function public.core_complete_registration(
  p_first_name text,p_last_name text,p_birth_date date default null,p_gender text default null,
  p_country text default null,p_region text default null,p_city text default null,
  p_whatsapp_phone text default null,p_whatsapp_opt_in boolean default false,p_invite_token_hash text default null
)
returns jsonb language plpgsql security definer
set search_path to 'pg_catalog','public','private','auth'
as $function$
declare
  v_uid uuid:=auth.uid(); v_email text; v_legacy_id text; v_legacy jsonb; v_invite_id uuid;
  v_status text:='ACTIVE'; v_display text; v_memberships integer:=0; v_is_bootstrap_admin boolean:=false;
begin
  if v_uid is null then raise exception 'Authentification requise'; end if;
  select lower(email) into v_email from auth.users where id=v_uid and email_confirmed_at is not null and deleted_at is null;
  if v_email is null then raise exception 'Adresse e-mail non vérifiée'; end if;
  if length(trim(coalesce(p_first_name,'')))<2 or length(trim(coalesce(p_last_name,'')))<2 then raise exception 'Prénom et nom requis (2 caractères minimum)'; end if;
  if nullif(trim(coalesce(p_whatsapp_phone,'')),'') is not null and not coalesce(p_whatsapp_opt_in,false) then raise exception 'Consentement WhatsApp requis'; end if;
  v_display:=left(trim(p_first_name)||' '||trim(p_last_name),80);
  select exists(select 1 from private.core_admin_bootstrap_allowlist a where lower(a.email)=v_email) into v_is_bootstrap_admin;
  select legacy_id,legacy_payload into v_legacy_id,v_legacy from public.users
  where lower(coalesce(legacy_payload->>'google_email',legacy_payload->>'email',''))=v_email
  order by imported_at desc nulls last limit 1;

  if v_legacy_id is null and not v_is_bootstrap_admin then
    if coalesce(p_invite_token_hash,'') !~ '^[0-9a-f]{64}$' or coalesce(trim(p_whatsapp_phone),'') !~ '^\+[1-9][0-9]{7,14}$' then
      raise exception 'Une invitation personnelle valide et le téléphone international correspondant sont nécessaires';
    end if;
    select id into v_invite_id from private.core_access_invitations
    where token_hash=p_invite_token_hash and email=v_email and phone_e164=trim(p_whatsapp_phone)
      and redeemed_at is null and revoked_at is null and expires_at>now() for update;
    if v_invite_id is null then raise exception 'Invitation invalide, expirée, déjà utilisée ou non destinée à cette adresse et à ce téléphone'; end if;
    update private.core_access_invitations set redeemed_at=now(),redeemed_by=v_uid
    where id=v_invite_id and redeemed_at is null and revoked_at is null;
    if not found then raise exception 'Cette invitation a déjà été utilisée'; end if;
  elsif v_legacy_id is not null then
    v_status:=case when upper(coalesce(v_legacy->>'status','ACTIVE')) in ('ACTIVE','APPROVED','VERIFIED') then 'ACTIVE' else 'PENDING' end;
  end if;

  insert into public.core_profiles as cp (
    id,email,display_name,first_name,last_name,birth_date,gender,country,region,city,bio,discoverable,
    whatsapp_phone,whatsapp_opt_in_at,plan,account_status,platform_role,legacy_user_id,created_at,updated_at
  ) values (
    v_uid,v_email,v_display,trim(p_first_name),trim(p_last_name),p_birth_date,
    nullif(trim(coalesce(p_gender,'')),''),nullif(trim(coalesce(p_country,'')),''),nullif(trim(coalesce(p_region,'')),''),
    nullif(trim(coalesce(p_city,'')),''),coalesce(v_legacy->>'bio',''),coalesce((v_legacy->>'discoverable')::boolean,true),
    nullif(trim(coalesce(p_whatsapp_phone,'')),''),case when coalesce(p_whatsapp_opt_in,false) then now() else null end,
    coalesce(v_legacy->>'plan','FREE'),v_status,case when v_is_bootstrap_admin then 'ADMIN' else 'MEMBER' end,v_legacy_id,now(),now()
  )
  on conflict(id) do update set
    email=excluded.email,display_name=excluded.display_name,first_name=excluded.first_name,last_name=excluded.last_name,
    birth_date=coalesce(excluded.birth_date,cp.birth_date),gender=coalesce(excluded.gender,cp.gender),
    country=coalesce(excluded.country,cp.country),region=coalesce(excluded.region,cp.region),city=coalesce(excluded.city,cp.city),
    whatsapp_phone=excluded.whatsapp_phone,whatsapp_opt_in_at=excluded.whatsapp_opt_in_at,
    platform_role=case when v_is_bootstrap_admin then 'ADMIN' else cp.platform_role end,
    legacy_user_id=coalesce(cp.legacy_user_id,excluded.legacy_user_id),updated_at=now();

  if v_legacy_id is not null then
    insert into public.core_memberships(user_id,group_id,role,status,muted,joined_at)
    select v_uid,nullif(m.legacy_payload->>'group_id','')::uuid,
      case when upper(coalesce(m.legacy_payload->>'role','MEMBER')) in ('ADMIN','OWNER') then 'ADMIN' else 'MEMBER' end,
      case when upper(coalesce(m.legacy_payload->>'status','ACTIVE')) in ('ACTIVE','LEFT','REMOVED') then upper(m.legacy_payload->>'status') else 'ACTIVE' end,
      coalesce((m.legacy_payload->>'muted')::boolean,false),coalesce(nullif(m.legacy_payload->>'joined_at','')::timestamptz,now())
    from public.memberships m join public.core_groups g on g.id=nullif(m.legacy_payload->>'group_id','')::uuid
    where m.legacy_payload->>'user_id'=v_legacy_id
    on conflict(user_id,group_id) do update set role=excluded.role,status=excluded.status,muted=excluded.muted;
    get diagnostics v_memberships=row_count;
  end if;

  return jsonb_build_object('ok',true,'accountStatus',v_status,'legacyLinked',v_legacy_id is not null,'membershipsImported',v_memberships);
end;
$function$;

drop policy if exists core_posts_select_members on public.core_posts;
create policy core_posts_select_members on public.core_posts for select to authenticated
using ((public.core_is_group_member(group_id) or public.core_is_platform_admin())
  and (status='ACTIVE' or author_id=auth.uid() or public.core_can_manage_group(group_id) or public.core_is_platform_admin()));

drop policy if exists core_posts_insert_members on public.core_posts;
create policy core_posts_insert_members on public.core_posts for insert to authenticated
with check (author_id=auth.uid() and (public.core_is_group_member(group_id) or public.core_is_platform_admin())
  and ((status='ACTIVE') or (status='PENDING_REVIEW' and public.core_is_platform_admin()))
  and exists(select 1 from public.core_groups g where g.id=core_posts.group_id and g.status='ACTIVE'
    and ((g.post_mode='ALL') or public.core_can_manage_group(g.id) or public.core_is_platform_admin())));

drop policy if exists core_reactions_select_member on public.core_reactions;
create policy core_reactions_select_member on public.core_reactions for select to authenticated
using (exists(select 1 from public.core_posts p where p.id=core_reactions.post_id
  and (public.core_is_group_member(p.group_id) or public.core_is_platform_admin())));

drop policy if exists core_reactions_manage_self on public.core_reactions;
create policy core_reactions_manage_self on public.core_reactions for all to authenticated
using (user_id=auth.uid())
with check (user_id=auth.uid() and exists(select 1 from public.core_posts p where p.id=core_reactions.post_id
  and p.status='ACTIVE' and (public.core_is_group_member(p.group_id) or public.core_is_platform_admin())));

drop policy if exists core_profiles_select_visible on public.core_profiles;
create policy core_profiles_select_visible on public.core_profiles for select to authenticated
using (id=auth.uid() or public.core_is_platform_admin() or public.core_can_view_public_profile(id));

revoke all on function public.core_can_start_email_verification(text,text,text) from public;
grant execute on function public.core_can_start_email_verification(text,text,text) to anon,authenticated;
revoke all on function public.core_create_access_invitation(text,text,text) from public;
grant execute on function public.core_create_access_invitation(text,text,text) to authenticated;
revoke all on function public.core_list_access_invitations() from public;
grant execute on function public.core_list_access_invitations() to authenticated;
revoke all on function public.core_revoke_access_invitation(uuid) from public;
grant execute on function public.core_revoke_access_invitation(uuid) to authenticated;
revoke all on function public.core_complete_registration(text,text,date,text,text,text,text,text,boolean,text) from public,anon;
grant execute on function public.core_complete_registration(text,text,date,text,text,text,text,text,boolean,text) to authenticated;
revoke all on function public.core_set_platform_admin(uuid,boolean) from public,anon;
grant execute on function public.core_set_platform_admin(uuid,boolean) to authenticated;
revoke all on function public.core_admin_set_account_status(uuid,text) from public,anon;
grant execute on function public.core_admin_set_account_status(uuid,text) to authenticated;
