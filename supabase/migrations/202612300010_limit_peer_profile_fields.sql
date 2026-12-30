-- Do not expose full private profile rows to group peers.
drop policy if exists core_profiles_select_group_peers on public.core_profiles;

create or replace function public.core_can_view_public_profile(p_target uuid)
returns boolean language sql stable security definer set search_path=public
as $$
 select p_target=auth.uid() or public.core_is_platform_admin() or exists(
  select 1 from public.core_memberships mine
  join public.core_memberships peer on peer.group_id=mine.group_id
  where mine.user_id=auth.uid() and mine.status='ACTIVE'
    and peer.user_id=p_target and peer.status='ACTIVE'
 );
$$;
revoke all on function public.core_can_view_public_profile(uuid) from public;
grant execute on function public.core_can_view_public_profile(uuid) to authenticated;

drop view if exists public.core_public_profiles;
create view public.core_public_profiles as
select p.id,p.display_name,p.first_name,p.last_name,p.country,p.region,p.city,p.bio,p.discoverable
from public.core_profiles p
where p.account_status='ACTIVE' and public.core_can_view_public_profile(p.id);
revoke all on public.core_public_profiles from public;
grant select on public.core_public_profiles to authenticated;
