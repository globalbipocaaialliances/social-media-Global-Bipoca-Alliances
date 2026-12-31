-- Events and RSVPs with atomic capacity enforcement.
create table if not exists public.core_events (
 id uuid primary key default gen_random_uuid(),
 group_id uuid references public.core_groups(id) on delete set null,
 title text not null check(char_length(title) between 3 and 120),
 description text not null default '' check(char_length(description)<=1000),
 location text not null default '' check(char_length(location)<=120),
 starts_at timestamptz not null,
 capacity integer not null default 0 check(capacity between 0 and 1000),
 created_by uuid not null references public.core_profiles(id),
 created_at timestamptz not null default now(),
 status text not null default 'ACTIVE' check(status in ('ACTIVE','CANCELLED','ENDED'))
);
create table if not exists public.core_event_rsvps (
 event_id uuid not null references public.core_events(id) on delete cascade,
 user_id uuid not null references public.core_profiles(id) on delete cascade,
 status text not null default 'GOING' check(status in ('GOING','CANCELLED')),
 created_at timestamptz not null default now(),
 primary key(event_id,user_id)
);
create index if not exists core_events_starts_idx on public.core_events(status,starts_at);
create index if not exists core_event_rsvps_event_status_idx on public.core_event_rsvps(event_id,status);

alter table public.core_events enable row level security;
alter table public.core_event_rsvps enable row level security;

drop policy if exists core_events_read_visible on public.core_events;
create policy core_events_read_visible on public.core_events for select to authenticated
using(status='ACTIVE' and (group_id is null or public.core_is_platform_admin() or public.core_is_group_member(group_id)));
drop policy if exists core_events_insert_allowed on public.core_events;
create policy core_events_insert_allowed on public.core_events for insert to authenticated
with check(created_by=auth.uid() and ((group_id is null and public.core_is_platform_admin()) or (group_id is not null and (public.core_is_platform_admin() or public.core_is_group_member(group_id)))));
drop policy if exists core_event_rsvps_read_visible on public.core_event_rsvps;
create policy core_event_rsvps_read_visible on public.core_event_rsvps for select to authenticated
using(exists(select 1 from public.core_events e where e.id=event_id and (e.group_id is null or public.core_is_platform_admin() or public.core_is_group_member(e.group_id))));
drop policy if exists core_event_rsvps_self on public.core_event_rsvps;
create policy core_event_rsvps_self on public.core_event_rsvps for all to authenticated
using(user_id=auth.uid()) with check(user_id=auth.uid());

grant select,insert on public.core_events to authenticated;
grant select,insert,update on public.core_event_rsvps to authenticated;

create or replace function public.core_rsvp_event(p_event uuid,p_going boolean)
returns void language plpgsql security definer set search_path=public
as $$
declare e public.core_events%rowtype; current_count integer;
begin
 select * into e from public.core_events where id=p_event and status='ACTIVE' for update;
 if not found then raise exception 'Événement introuvable'; end if;
 if e.group_id is not null and not public.core_is_platform_admin() and not public.core_is_group_member(e.group_id) then raise exception 'Événement introuvable'; end if;
 if p_going then
  select count(*) into current_count from public.core_event_rsvps where event_id=p_event and status='GOING';
  if e.capacity>0 and current_count>=e.capacity and not exists(select 1 from public.core_event_rsvps where event_id=p_event and user_id=auth.uid() and status='GOING') then
   raise exception 'Cet événement est complet';
  end if;
  insert into public.core_event_rsvps(event_id,user_id,status,created_at) values(p_event,auth.uid(),'GOING',now())
  on conflict(event_id,user_id) do update set status='GOING',created_at=excluded.created_at;
 else
  update public.core_event_rsvps set status='CANCELLED' where event_id=p_event and user_id=auth.uid();
 end if;
end;
$$;

create or replace function public.core_cancel_event(p_event uuid)
returns void language plpgsql security definer set search_path=public
as $$
declare owner_id uuid;
begin
 select created_by into owner_id from public.core_events where id=p_event and status='ACTIVE';
 if owner_id is null then raise exception 'Événement introuvable'; end if;
 if owner_id<>auth.uid() and not public.core_is_platform_admin() then raise exception 'Action non autorisée'; end if;
 update public.core_events set status='CANCELLED' where id=p_event;
end;
$$;
revoke all on function public.core_rsvp_event(uuid,boolean) from public;
revoke all on function public.core_cancel_event(uuid) from public;
grant execute on function public.core_rsvp_event(uuid,boolean) to authenticated;
grant execute on function public.core_cancel_event(uuid) to authenticated;
