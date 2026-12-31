drop trigger if exists core_profiles_import_legacy_posts on public.core_profiles;
drop function if exists private.import_legacy_posts_for_profile();

CREATE OR REPLACE FUNCTION public.core_complete_registration(p_first_name text, p_last_name text, p_birth_date date DEFAULT NULL::date, p_gender text DEFAULT NULL::text, p_country text DEFAULT NULL::text, p_region text DEFAULT NULL::text, p_city text DEFAULT NULL::text, p_whatsapp_phone text DEFAULT NULL::text, p_whatsapp_opt_in boolean DEFAULT false, p_invite_token_hash text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'private'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_legacy_id text;
  v_legacy jsonb;
  v_invite_id text;
  v_invite jsonb;
  v_group_id uuid;
  v_status text := 'ACTIVE';
  v_display text;
  v_memberships integer := 0;
  v_posts integer := 0;
  v_is_bootstrap_admin boolean := false;
begin
  if v_uid is null then raise exception 'Authentification requise'; end if;

  select lower(email) into v_email
  from auth.users
  where id = v_uid and email_confirmed_at is not null and deleted_at is null;

  if v_email is null then raise exception 'Adresse e-mail non vérifiée'; end if;

  if length(trim(coalesce(p_first_name, ''))) < 2
     or length(trim(coalesce(p_last_name, ''))) < 2 then
    raise exception 'Prénom et nom requis (2 caractères minimum)';
  end if;

  if nullif(trim(coalesce(p_whatsapp_phone, '')), '') is not null
     and not coalesce(p_whatsapp_opt_in, false) then
    raise exception 'Consentement WhatsApp requis';
  end if;

  v_display := left(trim(p_first_name) || ' ' || trim(p_last_name), 80);

  select exists (
    select 1 from private.core_admin_bootstrap_allowlist a
    where lower(a.email) = v_email
  ) into v_is_bootstrap_admin;

  select legacy_id, legacy_payload
  into v_legacy_id, v_legacy
  from public.users
  where lower(coalesce(legacy_payload->>'google_email', legacy_payload->>'email', '')) = v_email
  order by imported_at desc nulls last
  limit 1;

  if v_legacy_id is null and not v_is_bootstrap_admin then
    if p_invite_token_hash is null or length(p_invite_token_hash) <> 64 then
      raise exception 'Une invitation valide est nécessaire pour créer un nouveau compte';
    end if;

    select legacy_id, legacy_payload
    into v_invite_id, v_invite
    from public.invitation
    where legacy_payload->>'token_hash' = p_invite_token_hash
      and legacy_payload->>'status' = 'ACTIVE'
      and coalesce((legacy_payload->>'expires_at')::timestamptz, now() + interval '1 minute') > now()
      and coalesce((legacy_payload->>'use_count')::integer, 0) < coalesce((legacy_payload->>'max_uses')::integer, 1)
    for update;

    if v_invite_id is null then
      raise exception 'Invitation invalide, expirée ou déjà utilisée';
    end if;

    v_group_id := nullif(v_invite->>'group_id', '')::uuid;

    update public.invitation
    set legacy_payload = jsonb_set(
          legacy_payload,
          '{use_count}',
          to_jsonb(coalesce((legacy_payload->>'use_count')::integer, 0) + 1),
          true
        ),
        updated_at = now()
    where legacy_id = v_invite_id;
  elsif v_legacy_id is not null then
    v_status := case
      when upper(coalesce(v_legacy->>'status', 'ACTIVE')) in ('ACTIVE', 'APPROVED', 'VERIFIED') then 'ACTIVE'
      else 'PENDING'
    end;
  end if;

  insert into public.core_profiles as cp (
    id, email, display_name, first_name, last_name, birth_date, gender, country, region, city,
    bio, discoverable, whatsapp_phone, whatsapp_opt_in_at, plan, account_status, platform_role,
    legacy_user_id, created_at, updated_at
  ) values (
    v_uid, v_email, v_display, trim(p_first_name), trim(p_last_name), p_birth_date,
    nullif(trim(coalesce(p_gender, '')), ''),
    nullif(trim(coalesce(p_country, '')), ''),
    nullif(trim(coalesce(p_region, '')), ''),
    nullif(trim(coalesce(p_city, '')), ''),
    coalesce(v_legacy->>'bio', ''),
    coalesce((v_legacy->>'discoverable')::boolean, true),
    nullif(trim(coalesce(p_whatsapp_phone, '')), ''),
    case when coalesce(p_whatsapp_opt_in, false) then now() else null end,
    coalesce(v_legacy->>'plan', 'FREE'),
    v_status,
    case when v_is_bootstrap_admin then 'ADMIN' else 'MEMBER' end,
    v_legacy_id,
    now(),
    now()
  )
  on conflict (id) do update set
    email = excluded.email,
    display_name = excluded.display_name,
    first_name = excluded.first_name,
    last_name = excluded.last_name,
    birth_date = coalesce(excluded.birth_date, cp.birth_date),
    gender = coalesce(excluded.gender, cp.gender),
    country = coalesce(excluded.country, cp.country),
    region = coalesce(excluded.region, cp.region),
    city = coalesce(excluded.city, cp.city),
    whatsapp_phone = excluded.whatsapp_phone,
    whatsapp_opt_in_at = excluded.whatsapp_opt_in_at,
    account_status = excluded.account_status,
    platform_role = case when v_is_bootstrap_admin then 'ADMIN' else cp.platform_role end,
    legacy_user_id = coalesce(cp.legacy_user_id, excluded.legacy_user_id),
    updated_at = now();

  if v_legacy_id is not null then
    insert into public.core_memberships(user_id, group_id, role, status, muted, joined_at)
    select
      v_uid,
      nullif(m.legacy_payload->>'group_id', '')::uuid,
      case when upper(coalesce(m.legacy_payload->>'role', 'MEMBER')) in ('ADMIN', 'OWNER') then 'ADMIN' else 'MEMBER' end,
      case when upper(coalesce(m.legacy_payload->>'status', 'ACTIVE')) in ('ACTIVE', 'LEFT', 'REMOVED') then upper(m.legacy_payload->>'status') else 'ACTIVE' end,
      coalesce((m.legacy_payload->>'muted')::boolean, false),
      coalesce(nullif(m.legacy_payload->>'joined_at', '')::timestamptz, now())
    from public.memberships m
    join public.core_groups g on g.id = nullif(m.legacy_payload->>'group_id', '')::uuid
    where m.legacy_payload->>'user_id' = v_legacy_id
    on conflict (user_id, group_id) do update
      set role = excluded.role, status = excluded.status, muted = excluded.muted;

    get diagnostics v_memberships = row_count;

    insert into public.core_posts (
      group_id, author_id, body, status, parent_id, pinned,
      created_at, edited_at, legacy_post_id
    )
    select
      nullif(p.legacy_payload->>'group_id', '')::uuid,
      v_uid,
      left(coalesce(p.legacy_payload->>'body', ''), 5000),
      case upper(coalesce(p.legacy_payload->>'status', 'ACTIVE'))
        when 'ACTIVE' then 'ACTIVE'
        when 'PENDING_REVIEW' then 'PENDING_REVIEW'
        when 'REMOVED' then 'REMOVED'
        when 'DELETED' then 'DELETED'
        else 'REMOVED'
      end,
      null,
      false,
      coalesce(nullif(p.legacy_payload->>'created_at', '')::timestamptz, now()),
      nullif(p.legacy_payload->>'edited_at', '')::timestamptz,
      p.legacy_payload->>'post_id'
    from public.posts p
    join public.core_groups g on g.id = nullif(p.legacy_payload->>'group_id', '')::uuid
    where p.legacy_payload->>'author_user_id' = v_legacy_id
      and nullif(p.legacy_payload->>'post_id', '') is not null
      and length(coalesce(p.legacy_payload->>'body', '')) <= 5000
    on conflict (legacy_post_id) where legacy_post_id is not null do nothing;

    get diagnostics v_posts = row_count;

    update public.core_posts child
    set parent_id = parent.id
    from public.posts child_source
    join public.posts parent_source
      on parent_source.legacy_payload->>'post_id' = child_source.legacy_payload->>'parent_post_id'
    join public.core_posts parent
      on parent.legacy_post_id = parent_source.legacy_payload->>'post_id'
    where child.legacy_post_id = child_source.legacy_payload->>'post_id'
      and child.parent_id is null
      and parent.id <> child.id;
  elsif v_group_id is not null then
    insert into public.core_memberships(user_id, group_id, role, status, muted, joined_at)
    select v_uid, v_group_id, 'MEMBER', 'ACTIVE', false, now()
    where exists (select 1 from public.core_groups where id = v_group_id)
    on conflict (user_id, group_id) do nothing;

    get diagnostics v_memberships = row_count;
  end if;

  return jsonb_build_object(
    'ok', true,
    'accountStatus', v_status,
    'legacyLinked', v_legacy_id is not null,
    'membershipsImported', v_memberships,
    'postsImported', v_posts
  );
end;
$function$

