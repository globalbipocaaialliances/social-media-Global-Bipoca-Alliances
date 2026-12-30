-- Messaging, administration inbox, notifications, calls and meetings.
create table if not exists public.core_conversations (
  id uuid primary key default gen_random_uuid(),
  is_self_note boolean not null default false,
  created_by uuid not null references public.core_profiles(id),
  status text not null default 'ACTIVE' check(status in ('ACTIVE','ARCHIVED')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_message_at timestamptz
);
create table if not exists public.core_conversation_participants (
  conversation_id uuid not null references public.core_conversations(id) on delete cascade,
  user_id uuid not null references public.core_profiles(id) on delete cascade,
  last_read_at timestamptz,
  joined_at timestamptz not null default now(),
  primary key(conversation_id,user_id)
);
create table if not exists public.core_direct_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.core_conversations(id) on delete cascade,
  sender_id uuid not null references public.core_profiles(id),
  body text not null default '',
  parent_id uuid references public.core_direct_messages(id) on delete set null,
  status text not null default 'ACTIVE' check(status in ('ACTIVE','DELETED','PENDING_REVIEW')),
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  constraint core_direct_messages_body_length check(char_length(body)<=5000)
);
create table if not exists public.core_blocks (
  blocker_id uuid not null references public.core_profiles(id) on delete cascade,
  blocked_id uuid not null references public.core_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(blocker_id,blocked_id),
  check(blocker_id<>blocked_id)
);
create table if not exists public.core_admin_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.core_profiles(id) on delete cascade,
  subject text not null check(char_length(subject) between 1 and 120),
  body text not null check(char_length(body) between 1 and 2000),
  status text not null default 'OPEN' check(status in ('OPEN','ANSWERED','CLOSED')),
  reply text not null default '',
  created_at timestamptz not null default now(),
  replied_at timestamptz
);
create table if not exists public.core_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.core_profiles(id) on delete cascade,
  type text not null default 'INFO',
  title text not null check(char_length(title)<=120),
  body text not null default '' check(char_length(body)<=200),
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create table if not exists public.core_meetings (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.core_groups(id) on delete cascade,
  title text not null check(char_length(title) between 3 and 120),
  room text not null unique,
  starts_at timestamptz,
  created_by uuid not null references public.core_profiles(id),
  created_at timestamptz not null default now(),
  status text not null default 'ACTIVE' check(status in ('ACTIVE','ENDED'))
);
create table if not exists public.core_calls (
  id uuid primary key default gen_random_uuid(),
  caller_id uuid not null references public.core_profiles(id),
  callee_id uuid not null references public.core_profiles(id),
  call_type text not null check(call_type in ('voice','video')),
  room text not null unique,
  created_at timestamptz not null default now(),
  status text not null default 'RINGING' check(status in ('RINGING','ACCEPTED','DECLINED','MISSED','ENDED')),
  check(caller_id<>callee_id)
);
create index if not exists core_messages_conversation_created_idx on public.core_direct_messages(conversation_id,created_at desc);
create index if not exists core_notifications_user_created_idx on public.core_notifications(user_id,created_at desc);
create index if not exists core_calls_callee_status_idx on public.core_calls(callee_id,status,created_at desc);

create or replace function public.core_can_message(p_other uuid)
returns boolean language sql stable security definer set search_path=public
as $$
 select p_other=auth.uid()
 or (
  exists(select 1 from public.core_profiles p where p.id=p_other and p.account_status='ACTIVE')
  and not exists(select 1 from public.core_blocks b where (b.blocker_id=auth.uid() and b.blocked_id=p_other) or (b.blocker_id=p_other and b.blocked_id=auth.uid()))
  and exists(select 1 from public.core_memberships a join public.core_memberships b on b.group_id=a.group_id
    where a.user_id=auth.uid() and a.status='ACTIVE' and b.user_id=p_other and b.status='ACTIVE')
 );
$$;

alter table public.core_conversations enable row level security;
alter table public.core_conversation_participants enable row level security;
alter table public.core_direct_messages enable row level security;
alter table public.core_blocks enable row level security;
alter table public.core_admin_messages enable row level security;
alter table public.core_notifications enable row level security;
alter table public.core_meetings enable row level security;
alter table public.core_calls enable row level security;

drop policy if exists core_conv_participant_read on public.core_conversations;
create policy core_conv_participant_read on public.core_conversations for select to authenticated
using(exists(select 1 from public.core_conversation_participants p where p.conversation_id=id and p.user_id=auth.uid()));
drop policy if exists core_conv_participant_insert on public.core_conversations;
create policy core_conv_participant_insert on public.core_conversations for insert to authenticated with check(created_by=auth.uid());
drop policy if exists core_conv_participant_update on public.core_conversations;
create policy core_conv_participant_update on public.core_conversations for update to authenticated
using(exists(select 1 from public.core_conversation_participants p where p.conversation_id=id and p.user_id=auth.uid()))
with check(exists(select 1 from public.core_conversation_participants p where p.conversation_id=id and p.user_id=auth.uid()));

drop policy if exists core_conv_members_read on public.core_conversation_participants;
create policy core_conv_members_read on public.core_conversation_participants for select to authenticated using(user_id=auth.uid() or exists(select 1 from public.core_conversation_participants mine where mine.conversation_id=conversation_id and mine.user_id=auth.uid()));
drop policy if exists core_conv_members_insert on public.core_conversation_participants;
create policy core_conv_members_insert on public.core_conversation_participants for insert to authenticated with check(
 user_id=auth.uid() or exists(select 1 from public.core_conversation_participants mine where mine.conversation_id=conversation_id and mine.user_id=auth.uid() and public.core_can_message(user_id))
);
drop policy if exists core_conv_members_update on public.core_conversation_participants;
create policy core_conv_members_update on public.core_conversation_participants for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());

drop policy if exists core_dm_read on public.core_direct_messages;
create policy core_dm_read on public.core_direct_messages for select to authenticated using(exists(select 1 from public.core_conversation_participants p where p.conversation_id=conversation_id and p.user_id=auth.uid()));
drop policy if exists core_dm_insert on public.core_direct_messages;
create policy core_dm_insert on public.core_direct_messages for insert to authenticated with check(sender_id=auth.uid() and exists(select 1 from public.core_conversation_participants p where p.conversation_id=conversation_id and p.user_id=auth.uid()));
drop policy if exists core_dm_update on public.core_direct_messages;
create policy core_dm_update on public.core_direct_messages for update to authenticated using(sender_id=auth.uid() or public.core_is_platform_admin()) with check(sender_id=auth.uid() or public.core_is_platform_admin());

drop policy if exists core_blocks_self on public.core_blocks;
create policy core_blocks_self on public.core_blocks for all to authenticated using(blocker_id=auth.uid()) with check(blocker_id=auth.uid());
drop policy if exists core_admin_messages_owner_read on public.core_admin_messages;
create policy core_admin_messages_owner_read on public.core_admin_messages for select to authenticated using(user_id=auth.uid() or public.core_is_platform_admin());
drop policy if exists core_admin_messages_owner_insert on public.core_admin_messages;
create policy core_admin_messages_owner_insert on public.core_admin_messages for insert to authenticated with check(user_id=auth.uid());
drop policy if exists core_admin_messages_admin_update on public.core_admin_messages;
create policy core_admin_messages_admin_update on public.core_admin_messages for update to authenticated using(public.core_is_platform_admin()) with check(public.core_is_platform_admin());
drop policy if exists core_notifications_owner on public.core_notifications;
create policy core_notifications_owner on public.core_notifications for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
drop policy if exists core_meetings_member_read on public.core_meetings;
create policy core_meetings_member_read on public.core_meetings for select to authenticated using(public.core_is_platform_admin() or public.core_is_group_member(group_id));
drop policy if exists core_meetings_member_insert on public.core_meetings;
create policy core_meetings_member_insert on public.core_meetings for insert to authenticated with check(created_by=auth.uid() and (public.core_is_platform_admin() or public.core_is_group_member(group_id)));
drop policy if exists core_meetings_owner_update on public.core_meetings;
create policy core_meetings_owner_update on public.core_meetings for update to authenticated using(created_by=auth.uid() or public.core_is_platform_admin()) with check(created_by=auth.uid() or public.core_is_platform_admin());
drop policy if exists core_calls_party_read on public.core_calls;
create policy core_calls_party_read on public.core_calls for select to authenticated using(caller_id=auth.uid() or callee_id=auth.uid());
drop policy if exists core_calls_caller_insert on public.core_calls;
create policy core_calls_caller_insert on public.core_calls for insert to authenticated with check(caller_id=auth.uid() and public.core_can_message(callee_id));
drop policy if exists core_calls_callee_update on public.core_calls;
create policy core_calls_callee_update on public.core_calls for update to authenticated using(callee_id=auth.uid()) with check(callee_id=auth.uid());

grant select,insert,update on public.core_conversations to authenticated;
grant select,insert,update on public.core_conversation_participants to authenticated;
grant select,insert,update on public.core_direct_messages to authenticated;
grant select,insert,delete on public.core_blocks to authenticated;
grant select,insert,update on public.core_admin_messages to authenticated;
grant select,update on public.core_notifications to authenticated;
grant select,insert,update on public.core_meetings to authenticated;
grant select,insert,update on public.core_calls to authenticated;
