-- Creates Supabase Auth profiles and assigns ADMIN only to a private allowlisted email.
-- Supabase Auth must still complete email OTP verification before a session is issued.
-- The allowlist seed is intentionally managed outside Git to avoid committing PII.

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.core_admin_bootstrap_allowlist (
  email text primary key,
  created_at timestamptz not null default now()
);
revoke all on table private.core_admin_bootstrap_allowlist from public, anon, authenticated;

create or replace function public.core_create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_role text;
begin
  v_role := case
    when exists (
      select 1 from private.core_admin_bootstrap_allowlist a
      where lower(a.email) = lower(coalesce(new.email, ''))
    ) then 'ADMIN'
    else 'MEMBER'
  end;

  insert into public.core_profiles(
    id, email, display_name, first_name, last_name, platform_role, account_status
  )
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data->>'display_name', ''),
    coalesce(new.raw_user_meta_data->>'first_name', ''),
    coalesce(new.raw_user_meta_data->>'last_name', ''),
    v_role,
    'ACTIVE'
  )
  on conflict (id) do update
    set email = excluded.email,
        platform_role = case
          when exists (
            select 1 from private.core_admin_bootstrap_allowlist a
            where lower(a.email) = lower(coalesce(new.email, ''))
          ) then 'ADMIN'
          else public.core_profiles.platform_role
        end;

  return new;
end;
$function$;

revoke execute on function public.core_create_profile_for_auth_user()
from public, anon, authenticated;
