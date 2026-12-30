-- Restrict direct status changes; all lifecycle transitions go through checked functions.
revoke update on public.core_polls from authenticated;
revoke update on public.core_opportunities from authenticated;
revoke update on public.core_poll_votes from authenticated;
grant update(option_index,created_at) on public.core_poll_votes to authenticated;

drop policy if exists core_poll_votes_update_self on public.core_poll_votes;
create policy core_poll_votes_update_self on public.core_poll_votes for update to authenticated
using(user_id=auth.uid())
with check(user_id=auth.uid() and exists(
 select 1 from public.core_polls p where p.id=poll_id and p.status='ACTIVE'
 and (public.core_is_platform_admin() or public.core_is_group_member(p.group_id))
));

create or replace function public.core_close_poll(p_poll uuid)
returns void language plpgsql security definer set search_path=public
as $$
declare owner_id uuid;
begin
 select created_by into owner_id from public.core_polls where id=p_poll and status='ACTIVE';
 if owner_id is null then raise exception 'Sondage introuvable ou terminé'; end if;
 if owner_id<>auth.uid() and not public.core_is_platform_admin() then raise exception 'Action non autorisée'; end if;
 update public.core_polls set status='CLOSED' where id=p_poll;
end;
$$;

create or replace function public.core_close_opportunity(p_id uuid)
returns void language plpgsql security definer set search_path=public
as $$
declare owner_id uuid;
begin
 select created_by into owner_id from public.core_opportunities where id=p_id and status in ('ACTIVE','PENDING');
 if owner_id is null then raise exception 'Opportunité introuvable'; end if;
 if owner_id<>auth.uid() and not public.core_is_platform_admin() then raise exception 'Action non autorisée'; end if;
 update public.core_opportunities set status='CLOSED' where id=p_id;
end;
$$;

create or replace function public.core_review_opportunity(p_id uuid,p_approve boolean)
returns void language plpgsql security definer set search_path=public
as $$
begin
 if not public.core_is_platform_admin() then raise exception 'Action réservée à un administrateur'; end if;
 update public.core_opportunities set status=case when p_approve then 'ACTIVE' else 'REJECTED' end
 where id=p_id and status='PENDING';
 if not found then raise exception 'Opportunité introuvable ou déjà traitée'; end if;
end;
$$;

revoke all on function public.core_close_poll(uuid) from public;
revoke all on function public.core_close_opportunity(uuid) from public;
revoke all on function public.core_review_opportunity(uuid,boolean) from public;
grant execute on function public.core_close_poll(uuid) to authenticated;
grant execute on function public.core_close_opportunity(uuid) to authenticated;
grant execute on function public.core_review_opportunity(uuid,boolean) to authenticated;
