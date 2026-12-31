-- Correct self-service profile and membership-leave permissions.
drop policy if exists core_profiles_update_self on public.core_profiles;
create policy core_profiles_update_self on public.core_profiles
for update to authenticated using (id=auth.uid()) with check (id=auth.uid());
revoke update on public.core_profiles from authenticated;
grant update (display_name,first_name,last_name,birth_date,gender,country,region,city,bio,discoverable,whatsapp_phone,whatsapp_opt_in_at,updated_at) on public.core_profiles to authenticated;

drop policy if exists core_memberships_leave_self on public.core_memberships;
create policy core_memberships_leave_self on public.core_memberships
for update to authenticated using (user_id=auth.uid() and status='ACTIVE')
with check (user_id=auth.uid() and status='LEFT');

-- Do not allow users to promote themselves or alter another member's membership.
revoke insert,update,delete on public.core_memberships from authenticated;
grant select on public.core_memberships to authenticated;
grant insert,update,delete on public.core_memberships to authenticated;
