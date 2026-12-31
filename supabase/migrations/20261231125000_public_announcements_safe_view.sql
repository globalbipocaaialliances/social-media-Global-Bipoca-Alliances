
create or replace view public.core_public_announcements
with (security_barrier=true)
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

create or replace function public.core_list_public_announcements()
returns jsonb language sql stable security invoker
set search_path to 'pg_catalog','public'
as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',a.id,'title',a.title,'body',a.body,'public',a.is_public,
    'status',a.status,'created_at',a.created_at
  ) order by a.created_at desc),'[]'::jsonb)
  from public.core_public_announcements a;
$function$;

revoke all on function public.core_list_public_announcements() from public;
grant execute on function public.core_list_public_announcements() to anon,authenticated;
