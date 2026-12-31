-- Group polls and community opportunities.
create table if not exists public.core_polls (
 id uuid primary key default gen_random_uuid(),
 group_id uuid not null references public.core_groups(id) on delete cascade,
 question text not null check(char_length(question) between 3 and 200),
 options jsonb not null check(jsonb_typeof(options)='array' and jsonb_array_length(options) between 2 and 6),
 created_by uuid not null references public.core_profiles(id),
 status text not null default 'ACTIVE' check(status in ('ACTIVE','CLOSED','REMOVED')),
 created_at timestamptz not null default now()
);
create table if not exists public.core_poll_votes (
 id uuid primary key default gen_random_uuid(),
 poll_id uuid not null references public.core_polls(id) on delete cascade,
 user_id uuid not null references public.core_profiles(id) on delete cascade,
 option_index integer not null check(option_index>=0),
 created_at timestamptz not null default now(),
 unique(poll_id,user_id)
);
create table if not exists public.core_opportunities (
 id uuid primary key default gen_random_uuid(),
 title text not null check(char_length(title) between 4 and 120),
 body text not null check(char_length(body) between 10 and 1500),
 category text not null check(category in ('EMPLOI','BENEVOLAT','FORMATION','EVENEMENT','AUTRE')),
 region text not null default '',
 link text not null default '',
 created_by uuid not null references public.core_profiles(id),
 status text not null default 'PENDING' check(status in ('PENDING','ACTIVE','REJECTED','CLOSED')),
 created_at timestamptz not null default now()
);
create index if not exists core_polls_group_created_idx on public.core_polls(group_id,created_at desc);
create index if not exists core_opportunities_status_created_idx on public.core_opportunities(status,created_at desc);

alter table public.core_polls enable row level security;
alter table public.core_poll_votes enable row level security;
alter table public.core_opportunities enable row level security;

drop policy if exists core_polls_read_member on public.core_polls;
create policy core_polls_read_member on public.core_polls for select to authenticated
using(public.core_is_platform_admin() or public.core_is_group_member(group_id));
drop policy if exists core_polls_insert_member on public.core_polls;
create policy core_polls_insert_member on public.core_polls for insert to authenticated
with check(created_by=auth.uid() and (public.core_is_platform_admin() or public.core_is_group_member(group_id)));
drop policy if exists core_polls_update_owner_admin on public.core_polls;
create policy core_polls_update_owner_admin on public.core_polls for update to authenticated
using(created_by=auth.uid() or public.core_is_platform_admin())
with check(created_by=auth.uid() or public.core_is_platform_admin());

drop policy if exists core_poll_votes_read_member on public.core_poll_votes;
create policy core_poll_votes_read_member on public.core_poll_votes for select to authenticated
using(exists(select 1 from public.core_polls p where p.id=poll_id and (public.core_is_platform_admin() or public.core_is_group_member(p.group_id))));
drop policy if exists core_poll_votes_insert_self on public.core_poll_votes;
create policy core_poll_votes_insert_self on public.core_poll_votes for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.core_polls p where p.id=poll_id and p.status='ACTIVE' and (public.core_is_platform_admin() or public.core_is_group_member(p.group_id))));
drop policy if exists core_poll_votes_update_self on public.core_poll_votes;
create policy core_poll_votes_update_self on public.core_poll_votes for update to authenticated
using(user_id=auth.uid()) with check(user_id=auth.uid());

drop policy if exists core_opportunities_read on public.core_opportunities;
create policy core_opportunities_read on public.core_opportunities for select to authenticated
using(status='ACTIVE' or created_by=auth.uid() or public.core_is_platform_admin());
drop policy if exists core_opportunities_insert_self on public.core_opportunities;
create policy core_opportunities_insert_self on public.core_opportunities for insert to authenticated
with check(created_by=auth.uid() and status in ('PENDING','ACTIVE'));
drop policy if exists core_opportunities_update_owner_admin on public.core_opportunities;
create policy core_opportunities_update_owner_admin on public.core_opportunities for update to authenticated
using(created_by=auth.uid() or public.core_is_platform_admin())
with check(created_by=auth.uid() or public.core_is_platform_admin());

grant select,insert,update on public.core_polls to authenticated;
grant select,insert,update on public.core_poll_votes to authenticated;
grant select,insert,update on public.core_opportunities to authenticated;
