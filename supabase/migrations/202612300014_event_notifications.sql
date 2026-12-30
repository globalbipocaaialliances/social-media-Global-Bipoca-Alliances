create or replace function public.core_emit_notification(
 p_user uuid,p_type text,p_title text,p_body text,p_context text,p_context_id uuid
) returns void language plpgsql security definer set search_path=public
as $$
declare allowed boolean := false;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if p_type='MESSAGE' and p_context='conversation' then
  allowed := public.core_is_conversation_participant(p_context_id)
    and exists(select 1 from public.core_conversation_participants p where p.conversation_id=p_context_id and p.user_id=p_user)
    and p_user<>auth.uid();
 elsif p_type='CALL' and p_context='call' then
  allowed := exists(select 1 from public.core_calls c where c.id=p_context_id and c.caller_id=auth.uid() and c.callee_id=p_user);
 elsif p_type='MEETING' and p_context='meeting' then
  allowed := exists(select 1 from public.core_meetings m join public.core_memberships x on x.group_id=m.group_id
    where m.id=p_context_id and m.created_by=auth.uid() and x.user_id=p_user and x.status='ACTIVE');
 elsif p_type='ADMIN' and p_context='admin_message' then
  allowed := public.core_is_platform_admin()
    and exists(select 1 from public.core_admin_messages m where m.id=p_context_id and m.user_id=p_user);
 elsif p_type='EVENT' and p_context='event_created' then
  allowed := exists(select 1 from public.core_events e join public.core_memberships x on x.group_id=e.group_id
    where e.id=p_context_id and e.created_by=auth.uid() and x.user_id=p_user and x.status='ACTIVE');
 elsif p_type='EVENT' and p_context='event_cancelled' then
  allowed := exists(select 1 from public.core_events e join public.core_event_rsvps r on r.event_id=e.id
    where e.id=p_context_id and e.created_by=auth.uid() and e.status='CANCELLED' and r.user_id=p_user and r.status='GOING');
 end if;
 if not allowed then raise exception 'Not allowed to notify this user'; end if;
 insert into public.core_notifications(user_id,type,title,body)
 values(p_user,left(coalesce(p_type,'INFO'),40),left(coalesce(p_title,''),120),left(coalesce(p_body,''),200));
end;
$$;
