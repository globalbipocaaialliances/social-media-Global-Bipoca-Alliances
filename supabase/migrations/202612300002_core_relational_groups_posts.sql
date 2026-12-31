-- Core relational domain, additive only. Legacy staging tables are preserved.
create extension if not exists pgcrypto;

create table if not exists public.core_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  display_name text not null default '',
  first_name text not null default '',
  last_name text not null default '',
  birth_date date,
  gender text not null default '',
  country text not null default '',
  region text not null default '',
  city text not null default '',
  bio text not null default '',
  discoverable boolean not null default false,
  whatsapp_phone text not null default '',
  whatsapp_opt_in_at timestamptz,
  plan text not null default 'FREE' check (plan in ('FREE','PREMIUM')),
  account_status text not null default 'ACTIVE' check (account_status in ('ACTIVE','PENDING','DISABLED')),
  platform_role text not null default 'MEMBER' check (platform_role in ('MEMBER','ADMIN')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.core_groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 2 and 80),
  description text not null default '',
  parent_id uuid references public.core_groups(id) on delete set null,
  created_by uuid not null references public.core_profiles(id),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','ARCHIVED')),
  rules text not null default '',
  post_mode text not null default 'ALL' check (post_mode in ('ALL','ADMINS')),
  allow_files boolean not null default true,
  slow_mode integer not null default 0 check (slow_mode in (0,30,60,300)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.core_memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.core_profiles(id) on delete cascade,
  group_id uuid not null references public.core_groups(id) on delete cascade,
  role text not null default 'MEMBER' check (role in ('MEMBER','ADMIN')),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','LEFT','REMOVED')),
  muted boolean not null default false,
  joined_at timestamptz not null default now(),
  unique(user_id, group_id)
);

create table if not exists public.core_group_access_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.core_profiles(id) on delete cascade,
  group_id uuid not null references public.core_groups(id) on delete cascade,
  message text not null default '',
  status text not null default 'PENDING' check (status in ('PENDING','APPROVED','REJECTED','CANCELLED')),
  requested_at timestamptz not null default now(),
  reviewed_by uuid references public.core_profiles(id),
  reviewed_at timestamptz,
  review_note text not null default '',
  unique(user_id, group_id, status)
);

create table if not exists public.core_posts (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.core_groups(id) on delete cascade,
  author_id uuid not null references public.core_profiles(id),
  body text not null default '',
  status text not null default 'ACTIVE' check (status in ('ACTIVE','PENDING_REVIEW','REMOVED','DELETED')),
  parent_id uuid references public.core_posts(id) on delete set null,
  pinned boolean not null default false,
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  constraint core_posts_body_length check (char_length(body) <= 5000)
);

create table if not exists public.core_reactions (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.core_posts(id) on delete cascade,
  user_id uuid not null references public.core_profiles(id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 16),
  created_at timestamptz not null default now(),
  unique(post_id,user_id,emoji)
);

create index if not exists core_memberships_user_status_idx on public.core_memberships(user_id,status);
create index if not exists core_memberships_group_status_idx on public.core_memberships(group_id,status);
create index if not exists core_posts_group_created_idx on public.core_posts(group_id,created_at desc);
create index if not exists core_access_group_status_idx on public.core_group_access_requests(group_id,status,requested_at);

create or replace function public.core_is_platform_admin()
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.core_profiles p where p.id=auth.uid() and p.platform_role='ADMIN' and p.account_status='ACTIVE'); $$;

create or replace function public.core_is_group_member(p_group uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.core_memberships m where m.group_id=p_group and m.user_id=auth.uid() and m.status='ACTIVE'); $$;

create or replace function public.core_can_manage_group(p_group uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select public.core_is_platform_admin() or exists(select 1 from public.core_memberships m where m.group_id=p_group and m.user_id=auth.uid() and m.status='ACTIVE' and m.role='ADMIN'); $$;

create or replace function public.core_create_profile_for_auth_user()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  insert into public.core_profiles(id,email,display_name,first_name,last_name)
  values(new.id,coalesce(new.email,''),coalesce(new.raw_user_meta_data->>'display_name',''),coalesce(new.raw_user_meta_data->>'first_name',''),coalesce(new.raw_user_meta_data->>'last_name',''))
  on conflict(id) do update set email=excluded.email;
  return new;
end;
$$;

drop trigger if exists core_auth_user_created on auth.users;
create trigger core_auth_user_created after insert on auth.users
for each row execute function public.core_create_profile_for_auth_user();

alter table public.core_profiles enable row level security;
alter table public.core_groups enable row level security;
alter table public.core_memberships enable row level security;
alter table public.core_group_access_requests enable row level security;
alter table public.core_posts enable row level security;
alter table public.core_reactions enable row level security;

drop policy if exists core_profiles_select_self on public.core_profiles;
create policy core_profiles_select_self on public.core_profiles for select to authenticated using (id=auth.uid() or public.core_is_platform_admin());
drop policy if exists core_profiles_update_self on public.core_profiles;
create policy core_profiles_update_self on public.core_profiles for update to authenticated using (id=auth.uid()) with check (id=auth.uid() and platform_role='MEMBER' and account_status= 'ACTIVE');

drop policy if exists core_groups_select_active on public.core_groups;
create policy core_groups_select_active on public.core_groups for select to authenticated using (status='ACTIVE' or public.core_can_manage_group(id));
drop policy if exists core_groups_insert_admin on public.core_groups;
create policy core_groups_insert_admin on public.core_groups for insert to authenticated with check (public.core_is_platform_admin() and created_by=auth.uid());
drop policy if exists core_groups_update_manager on public.core_groups;
create policy core_groups_update_manager on public.core_groups for update to authenticated using (public.core_can_manage_group(id)) with check (public.core_can_manage_group(id));

drop policy if exists core_memberships_select_related on public.core_memberships;
create policy core_memberships_select_related on public.core_memberships for select to authenticated using (user_id=auth.uid() or public.core_can_manage_group(group_id));
drop policy if exists core_memberships_manage_admin on public.core_memberships;
create policy core_memberships_manage_admin on public.core_memberships for all to authenticated using (public.core_can_manage_group(group_id)) with check (public.core_can_manage_group(group_id));

drop policy if exists core_access_select_related on public.core_group_access_requests;
create policy core_access_select_related on public.core_group_access_requests for select to authenticated using (user_id=auth.uid() or public.core_can_manage_group(group_id));
drop policy if exists core_access_insert_self on public.core_group_access_requests;
create policy core_access_insert_self on public.core_group_access_requests for insert to authenticated with check (user_id=auth.uid() and status='PENDING' and exists(select 1 from public.core_groups g where g.id=group_id and g.status='ACTIVE'));
drop policy if exists core_access_update_manager on public.core_group_access_requests;
create policy core_access_update_manager on public.core_group_access_requests for update to authenticated using (public.core_can_manage_group(group_id)) with check (public.core_can_manage_group(group_id));

drop policy if exists core_posts_select_members on public.core_posts;
create policy core_posts_select_members on public.core_posts for select to authenticated using (public.core_is_group_member(group_id) and (status='ACTIVE' or author_id=auth.uid() or public.core_can_manage_group(group_id)));
drop policy if exists core_posts_insert_members on public.core_posts;
create policy core_posts_insert_members on public.core_posts for insert to authenticated with check (
  author_id=auth.uid() and public.core_is_group_member(group_id) and
  (status='ACTIVE' or (status='PENDING_REVIEW' and public.core_is_platform_admin())) and
  exists(select 1 from public.core_groups g where g.id=group_id and g.status='ACTIVE' and (g.post_mode='ALL' or public.core_can_manage_group(g.id)))
);
drop policy if exists core_posts_update_author_manager on public.core_posts;
create policy core_posts_update_author_manager on public.core_posts for update to authenticated using (author_id=auth.uid() or public.core_can_manage_group(group_id)) with check (author_id=auth.uid() or public.core_can_manage_group(group_id));

drop policy if exists core_reactions_select_member on public.core_reactions;
create policy core_reactions_select_member on public.core_reactions for select to authenticated using (exists(select 1 from public.core_posts p where p.id=post_id and public.core_is_group_member(p.group_id)));
drop policy if exists core_reactions_manage_self on public.core_reactions;
create policy core_reactions_manage_self on public.core_reactions for all to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid() and exists(select 1 from public.core_posts p where p.id=post_id and p.status='ACTIVE' and public.core_is_group_member(p.group_id)));

grant select,update on public.core_profiles to authenticated;
grant select,insert,update on public.core_groups to authenticated;
grant select,insert,update,delete on public.core_memberships to authenticated;
grant select,insert,update on public.core_group_access_requests to authenticated;
grant select,insert,update on public.core_posts to authenticated;
grant select,insert,update,delete on public.core_reactions to authenticated;
