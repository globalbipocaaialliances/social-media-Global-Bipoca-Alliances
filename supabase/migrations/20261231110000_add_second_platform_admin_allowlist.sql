-- Authorize both designated platform administrator email addresses.
-- Passwords are managed by Supabase Auth and must never be stored in source code.
insert into private.core_admin_bootstrap_allowlist(email)
values
  ('tristanlutombo38@gmail.com'),
  ('globalbipocaaialliances@gmail.com')
on conflict (email) do nothing;
