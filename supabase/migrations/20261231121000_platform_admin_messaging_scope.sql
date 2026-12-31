create or replace function public.core_can_message(p_other uuid)
returns boolean language sql stable security definer
set search_path to 'public'
as $function$
 select p_other=auth.uid()
 or (
  exists(select 1 from public.core_profiles p where p.id=p_other and p.account_status='ACTIVE')
  and not exists(select 1 from public.core_blocks b where (b.blocker_id=auth.uid() and b.blocked_id=p_other) or (b.blocker_id=p_other and b.blocked_id=auth.uid()))
  and (
    public.core_is_platform_admin()
    or exists(select 1 from public.core_memberships a join public.core_memberships b on b.group_id=a.group_id
      where a.user_id=auth.uid() and a.status='ACTIVE' and b.user_id=p_other and b.status='ACTIVE')
  )
 );
$function$;
