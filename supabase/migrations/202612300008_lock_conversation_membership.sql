-- Prevent users from joining an existing private conversation by inserting themselves.
create or replace function public.core_can_add_conversation_participant(p_conversation uuid,p_user uuid)
returns boolean language sql stable security definer set search_path=public
as $$
 select case
  when p_user=auth.uid() then exists(
    select 1 from public.core_conversations c
    where c.id=p_conversation and c.created_by=auth.uid()
      and not exists(select 1 from public.core_conversation_participants p where p.conversation_id=c.id)
  )
  else public.core_is_conversation_participant(p_conversation) and public.core_can_message(p_user)
 end;
$$;
revoke all on function public.core_can_add_conversation_participant(uuid,uuid) from public;
grant execute on function public.core_can_add_conversation_participant(uuid,uuid) to authenticated;

drop policy if exists core_conv_members_insert on public.core_conversation_participants;
create policy core_conv_members_insert on public.core_conversation_participants
for insert to authenticated
with check(public.core_can_add_conversation_participant(conversation_id,user_id));
