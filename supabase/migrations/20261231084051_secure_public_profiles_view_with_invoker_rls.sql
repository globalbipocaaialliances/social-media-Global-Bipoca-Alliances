-- Remove the SECURITY DEFINER view behavior and enforce the caller's RLS.
-- Visibility remains limited to self, platform admins, and members sharing
-- an active group, through the existing core_can_view_public_profile predicate.
drop policy if exists core_profiles_select_self on public.core_profiles;

create policy core_profiles_select_visible
on public.core_profiles
for select
to authenticated
using (
  id = (select auth.uid())
  or (select public.core_can_view_public_profile(id))
);

alter view public.core_public_profiles set (security_invoker = true);
