-- SECURITY DEFINER helper avoids recursive RLS evaluation on participant membership.
create or replace function public.core_is_conversation_participant(p_conversation uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.core_conversation_participants p where p.conversation_id=p_conversation and p.user_id=auth.uid()); $$;
revoke all on function public.core_is_conversation_participant(uuid) from public;
grant execute on function public.core_is_conversation_participant(uuid) to authenticated;

drop policy if exists core_conv_participant_read on public.core_conversations;
create policy core_conv_participant_read on public.core_conversations for select to authenticated
using(public.core_is_conversation_participant(id));

drop policy if exists core_conv_members_read on public.core_conversation_participants;
create policy core_conv_members_read on public.core_conversation_participants
for select to authenticated using(user_id=auth.uid() or public.core_is_conversation_participant(conversation_id));

drop policy if exists core_conv_members_insert on public.core_conversation_participants;
create policy core_conv_members_insert on public.core_conversation_participants
for insert to authenticated with check (
 user_id=auth.uid() or (public.core_is_conversation_participant(conversation_id) and public.core_can_message(user_id))
);

drop policy if exists core_dm_read on public.core_direct_messages;
create policy core_dm_read on public.core_direct_messages for select to authenticated
using(public.core_is_conversation_participant(conversation_id));

drop policy if exists core_dm_insert on public.core_direct_messages;
create policy core_dm_insert on public.core_direct_messages for insert to authenticated
with check(sender_id=auth.uid() and public.core_is_conversation_participant(conversation_id));
