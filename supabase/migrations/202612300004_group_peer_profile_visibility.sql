-- Members of the same active group may see one another's public community profile names.
drop policy if exists core_profiles_select_group_peers on public.core_profiles;
create policy core_profiles_select_group_peers on public.core_profiles
for select to authenticated using (
  exists (
    select 1
    from public.core_memberships mine
    join public.core_memberships peer on peer.group_id=mine.group_id
    where mine.user_id=auth.uid() and mine.status='ACTIVE'
      and peer.user_id=core_profiles.id and peer.status='ACTIVE'
  )
);
