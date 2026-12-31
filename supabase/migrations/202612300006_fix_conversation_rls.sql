-- Qualify correlated participant identifiers to avoid tautological RLS predicates.
drop policy if exists core_conv_members_read on public.core_conversation_participants;
create policy core_conv_members_read on public.core_conversation_participants
for select to authenticated using (
  user_id=auth.uid() or exists(
    select 1 from public.core_conversation_participants mine
    where mine.conversation_id=core_conversation_participants.conversation_id
      and mine.user_id=auth.uid()
  )
);
drop policy if exists core_conv_members_insert on public.core_conversation_participants;
create policy core_conv_members_insert on public.core_conversation_participants
for insert to authenticated with check (
  user_id=auth.uid() or exists(
    select 1 from public.core_conversation_participants mine
    where mine.conversation_id=core_conversation_participants.conversation_id
      and mine.user_id=auth.uid() and public.core_can_message(core_conversation_participants.user_id)
  )
);
