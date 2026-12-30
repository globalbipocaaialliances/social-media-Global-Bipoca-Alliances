-- Global Bipoca Alliances: additive compatibility staging schema.

-- No existing tables or data are dropped or altered.

create schema if not exists app_private;

create table if not exists public.users (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint users_legacy_id_key unique (legacy_id)
);
create index if not exists users_legacy_created_at_idx on public.users(legacy_created_at desc);
alter table public.users enable row level security;

create table if not exists public.groups (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint groups_legacy_id_key unique (legacy_id)
);
create index if not exists groups_legacy_created_at_idx on public.groups(legacy_created_at desc);
alter table public.groups enable row level security;

create table if not exists public.memberships (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint memberships_legacy_id_key unique (legacy_id)
);
create index if not exists memberships_legacy_created_at_idx on public.memberships(legacy_created_at desc);
alter table public.memberships enable row level security;

create table if not exists public.group_access_requests (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint group_access_requests_legacy_id_key unique (legacy_id)
);
create index if not exists group_access_requests_legacy_created_at_idx on public.group_access_requests(legacy_created_at desc);
alter table public.group_access_requests enable row level security;

create table if not exists public.posts (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint posts_legacy_id_key unique (legacy_id)
);
create index if not exists posts_legacy_created_at_idx on public.posts(legacy_created_at desc);
alter table public.posts enable row level security;

create table if not exists public.attachments (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint attachments_legacy_id_key unique (legacy_id)
);
create index if not exists attachments_legacy_created_at_idx on public.attachments(legacy_created_at desc);
alter table public.attachments enable row level security;

create table if not exists public.invitation (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint invitation_legacy_id_key unique (legacy_id)
);
create index if not exists invitation_legacy_created_at_idx on public.invitation(legacy_created_at desc);
alter table public.invitation enable row level security;

create table if not exists public.audit_log (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint audit_log_legacy_id_key unique (legacy_id)
);
create index if not exists audit_log_legacy_created_at_idx on public.audit_log(legacy_created_at desc);
alter table public.audit_log enable row level security;

create table if not exists public.conversations (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint conversations_legacy_id_key unique (legacy_id)
);
create index if not exists conversations_legacy_created_at_idx on public.conversations(legacy_created_at desc);
alter table public.conversations enable row level security;

create table if not exists public.reactions (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint reactions_legacy_id_key unique (legacy_id)
);
create index if not exists reactions_legacy_created_at_idx on public.reactions(legacy_created_at desc);
alter table public.reactions enable row level security;

create table if not exists public.reports (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint reports_legacy_id_key unique (legacy_id)
);
create index if not exists reports_legacy_created_at_idx on public.reports(legacy_created_at desc);
alter table public.reports enable row level security;

create table if not exists public.blocked_contacts (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint blocked_contacts_legacy_id_key unique (legacy_id)
);
create index if not exists blocked_contacts_legacy_created_at_idx on public.blocked_contacts(legacy_created_at desc);
alter table public.blocked_contacts enable row level security;

create table if not exists public.auth_sessions (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint auth_sessions_legacy_id_key unique (legacy_id)
);
create index if not exists auth_sessions_legacy_created_at_idx on public.auth_sessions(legacy_created_at desc);
alter table public.auth_sessions enable row level security;

create table if not exists public.auth_challenges (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint auth_challenges_legacy_id_key unique (legacy_id)
);
create index if not exists auth_challenges_legacy_created_at_idx on public.auth_challenges(legacy_created_at desc);
alter table public.auth_challenges enable row level security;

create table if not exists public.admin_messages (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint admin_messages_legacy_id_key unique (legacy_id)
);
create index if not exists admin_messages_legacy_created_at_idx on public.admin_messages(legacy_created_at desc);
alter table public.admin_messages enable row level security;

create table if not exists public.meetings (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint meetings_legacy_id_key unique (legacy_id)
);
create index if not exists meetings_legacy_created_at_idx on public.meetings(legacy_created_at desc);
alter table public.meetings enable row level security;

create table if not exists public.announcements (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint announcements_legacy_id_key unique (legacy_id)
);
create index if not exists announcements_legacy_created_at_idx on public.announcements(legacy_created_at desc);
alter table public.announcements enable row level security;

create table if not exists public.calls (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint calls_legacy_id_key unique (legacy_id)
);
create index if not exists calls_legacy_created_at_idx on public.calls(legacy_created_at desc);
alter table public.calls enable row level security;

create table if not exists public.notifications (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint notifications_legacy_id_key unique (legacy_id)
);
create index if not exists notifications_legacy_created_at_idx on public.notifications(legacy_created_at desc);
alter table public.notifications enable row level security;

create table if not exists public.member_blocks (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint member_blocks_legacy_id_key unique (legacy_id)
);
create index if not exists member_blocks_legacy_created_at_idx on public.member_blocks(legacy_created_at desc);
alter table public.member_blocks enable row level security;

create table if not exists public.polls (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint polls_legacy_id_key unique (legacy_id)
);
create index if not exists polls_legacy_created_at_idx on public.polls(legacy_created_at desc);
alter table public.polls enable row level security;

create table if not exists public.poll_votes (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint poll_votes_legacy_id_key unique (legacy_id)
);
create index if not exists poll_votes_legacy_created_at_idx on public.poll_votes(legacy_created_at desc);
alter table public.poll_votes enable row level security;

create table if not exists public.opportunities (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint opportunities_legacy_id_key unique (legacy_id)
);
create index if not exists opportunities_legacy_created_at_idx on public.opportunities(legacy_created_at desc);
alter table public.opportunities enable row level security;

create table if not exists public.events (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint events_legacy_id_key unique (legacy_id)
);
create index if not exists events_legacy_created_at_idx on public.events(legacy_created_at desc);
alter table public.events enable row level security;

create table if not exists public.event_rsvps (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint event_rsvps_legacy_id_key unique (legacy_id)
);
create index if not exists event_rsvps_legacy_created_at_idx on public.event_rsvps(legacy_created_at desc);
alter table public.event_rsvps enable row level security;

create table if not exists public.favorites (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint favorites_legacy_id_key unique (legacy_id)
);
create index if not exists favorites_legacy_created_at_idx on public.favorites(legacy_created_at desc);
alter table public.favorites enable row level security;

create table if not exists public.settings (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint settings_legacy_id_key unique (legacy_id)
);
create index if not exists settings_legacy_created_at_idx on public.settings(legacy_created_at desc);
alter table public.settings enable row level security;

create table if not exists public.volunteer_hours (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint volunteer_hours_legacy_id_key unique (legacy_id)
);
create index if not exists volunteer_hours_legacy_created_at_idx on public.volunteer_hours(legacy_created_at desc);
alter table public.volunteer_hours enable row level security;

create table if not exists public.certificates (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint certificates_legacy_id_key unique (legacy_id)
);
create index if not exists certificates_legacy_created_at_idx on public.certificates(legacy_created_at desc);
alter table public.certificates enable row level security;

create table if not exists public.resources (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint resources_legacy_id_key unique (legacy_id)
);
create index if not exists resources_legacy_created_at_idx on public.resources(legacy_created_at desc);
alter table public.resources enable row level security;

create table if not exists public.surveys (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint surveys_legacy_id_key unique (legacy_id)
);
create index if not exists surveys_legacy_created_at_idx on public.surveys(legacy_created_at desc);
alter table public.surveys enable row level security;

create table if not exists public.survey_responses (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint survey_responses_legacy_id_key unique (legacy_id)
);
create index if not exists survey_responses_legacy_created_at_idx on public.survey_responses(legacy_created_at desc);
alter table public.survey_responses enable row level security;

create table if not exists public.warnings (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint warnings_legacy_id_key unique (legacy_id)
);
create index if not exists warnings_legacy_created_at_idx on public.warnings(legacy_created_at desc);
alter table public.warnings enable row level security;

create table if not exists public.community_tasks (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint community_tasks_legacy_id_key unique (legacy_id)
);
create index if not exists community_tasks_legacy_created_at_idx on public.community_tasks(legacy_created_at desc);
alter table public.community_tasks enable row level security;

create table if not exists public.community_statuses (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint community_statuses_legacy_id_key unique (legacy_id)
);
create index if not exists community_statuses_legacy_created_at_idx on public.community_statuses(legacy_created_at desc);
alter table public.community_statuses enable row level security;

create table if not exists public.scheduled_posts (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint scheduled_posts_legacy_id_key unique (legacy_id)
);
create index if not exists scheduled_posts_legacy_created_at_idx on public.scheduled_posts(legacy_created_at desc);
alter table public.scheduled_posts enable row level security;

create table if not exists public.typing_signals (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint typing_signals_legacy_id_key unique (legacy_id)
);
create index if not exists typing_signals_legacy_created_at_idx on public.typing_signals(legacy_created_at desc);
alter table public.typing_signals enable row level security;

create table if not exists public.announcement_reads (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint announcement_reads_legacy_id_key unique (legacy_id)
);
create index if not exists announcement_reads_legacy_created_at_idx on public.announcement_reads(legacy_created_at desc);
alter table public.announcement_reads enable row level security;

create table if not exists public.event_reminder_delivery (
 id uuid primary key default gen_random_uuid(),
 legacy_id text,
 legacy_payload jsonb not null default '{}'::jsonb,
 legacy_created_at timestamptz,
 imported_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint event_reminder_delivery_legacy_id_key unique (legacy_id)
);
create index if not exists event_reminder_delivery_legacy_created_at_idx on public.event_reminder_delivery(legacy_created_at desc);
alter table public.event_reminder_delivery enable row level security;

insert into storage.buckets (id,name,public,file_size_limit) values
 ('bipoca-media','bipoca-media',false,10485760),
 ('bipoca-avatars','bipoca-avatars',false,4194304)
on conflict (id) do nothing;