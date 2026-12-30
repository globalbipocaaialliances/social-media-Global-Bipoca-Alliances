create or replace function public.core_cancel_event(p_event uuid)
returns void language plpgsql security definer set search_path=public
as $$
declare e public.core_events%rowtype;
begin
 select * into e from public.core_events where id=p_event and status='ACTIVE' for update;
 if not found then raise exception 'Événement introuvable'; end if;
 if e.created_by<>auth.uid() and not public.core_is_platform_admin() then raise exception 'Action non autorisée'; end if;
 update public.core_events set status='CANCELLED' where id=p_event;
 insert into public.core_notifications(user_id,type,title,body)
 select r.user_id,'EVENT','❌ Événement annulé',left(e.title,200)
 from public.core_event_rsvps r
 where r.event_id=p_event and r.status='GOING' and r.user_id<>auth.uid();
end;
$$;
