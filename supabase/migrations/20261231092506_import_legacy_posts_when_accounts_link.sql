alter table public.core_posts
  add column if not exists legacy_post_id text;

create unique index if not exists core_posts_legacy_post_id_uidx
  on public.core_posts (legacy_post_id)
  where legacy_post_id is not null;

create or replace function private.import_legacy_posts_for_profile()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
begin
  if new.legacy_user_id is null then
    return new;
  end if;

  insert into public.core_posts (
    group_id, author_id, body, status, parent_id, pinned,
    created_at, edited_at, legacy_post_id
  )
  select
    nullif(p.legacy_payload->>'group_id', '')::uuid,
    new.id,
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
  join public.core_groups g
    on g.id = nullif(p.legacy_payload->>'group_id', '')::uuid
  where p.legacy_payload->>'author_user_id' = new.legacy_user_id
    and nullif(p.legacy_payload->>'post_id', '') is not null
    and length(coalesce(p.legacy_payload->>'body', '')) <= 5000
  on conflict (legacy_post_id) where legacy_post_id is not null do nothing;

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

  return new;
end;
$$;

revoke all on function private.import_legacy_posts_for_profile() from public, anon, authenticated;

drop trigger if exists core_profiles_import_legacy_posts on public.core_profiles;
create trigger core_profiles_import_legacy_posts
after insert or update of legacy_user_id on public.core_profiles
for each row
execute function private.import_legacy_posts_for_profile();

update public.core_profiles
set legacy_user_id = legacy_user_id
where legacy_user_id is not null;
