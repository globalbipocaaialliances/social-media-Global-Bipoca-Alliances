do $$
declare
  v_matches integer;
  v_uid uuid;
  v_legacy_id text;
begin
  select count(*) into v_matches
  from public.users u
  join auth.users a on lower(a.email)=lower(u.legacy_payload->>'google_email')
  where nullif(u.legacy_id,'') is not null;
  if v_matches <> 1 then
    raise exception 'Expected exactly one verified Auth-to-legacy identity match; found %', v_matches;
  end if;
  select a.id, u.legacy_id into v_uid, v_legacy_id
  from public.users u
  join auth.users a on lower(a.email)=lower(u.legacy_payload->>'google_email')
  where nullif(u.legacy_id,'') is not null;
  if exists (select 1 from public.core_profiles where id=v_uid and legacy_user_id is not null and legacy_user_id<>v_legacy_id) then
    raise exception 'Existing profile is already linked to a different legacy identity';
  end if;
  update public.core_profiles set legacy_user_id=v_legacy_id, updated_at=now()
  where id=v_uid and (legacy_user_id is null or legacy_user_id=v_legacy_id);
  insert into public.core_memberships(user_id,group_id,role,status,muted,joined_at)
  select v_uid, nullif(m.legacy_payload->>'group_id','')::uuid,
    case when upper(coalesce(m.legacy_payload->>'role','MEMBER')) in ('ADMIN','OWNER') then 'ADMIN' else 'MEMBER' end,
    'ACTIVE', coalesce((m.legacy_payload->>'muted')::boolean,false),
    coalesce(nullif(m.legacy_payload->>'joined_at','')::timestamptz,now())
  from public.memberships m
  join public.core_groups g on g.id=nullif(m.legacy_payload->>'group_id','')::uuid
  where m.legacy_payload->>'user_id'=v_legacy_id
    and upper(coalesce(m.legacy_payload->>'status','ACTIVE'))='ACTIVE'
  on conflict do nothing;
end $$;
