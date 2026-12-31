
drop view if exists public.core_public_announcements;
drop policy if exists announcements_public_select on public.announcements;
create policy announcements_public_select on public.announcements
for select to anon,authenticated
using (
  coalesce(legacy_payload->>'status','ACTIVE')='ACTIVE'
  and coalesce((legacy_payload->>'public')::boolean,false)=true
);
grant select on public.announcements to anon,authenticated;

create view public.core_public_announcements
with (security_barrier=true,security_invoker=true)
as
select
  a.id,
  coalesce(a.legacy_payload->>'title','') as title,
  coalesce(a.legacy_payload->>'body','') as body,
  coalesce((a.legacy_payload->>'public')::boolean,false) as is_public,
  coalesce(a.legacy_payload->>'status','ACTIVE') as status,
  coalesce(a.legacy_payload->>'created_at',a.legacy_created_at::text) as created_at
from public.announcements a
where coalesce(a.legacy_payload->>'status','ACTIVE')='ACTIVE'
  and coalesce((a.legacy_payload->>'public')::boolean,false)=true;

grant select on public.core_public_announcements to anon,authenticated;
