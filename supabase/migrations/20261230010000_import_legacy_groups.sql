-- Additive, idempotent first normalized import.
-- The legacy creator identity is retained separately because only the main
-- administrator currently has a matching Supabase Auth account. Do not infer
-- ownership from the importing administrator; reconcile legacy_created_by
-- after the corresponding users claim/create their Supabase accounts.
alter table public.core_groups
  add column if not exists legacy_created_by text,
  add column if not exists legacy_payload jsonb;

insert into public.core_groups
  (id,name,description,parent_id,created_by,status,rules,post_mode,allow_files,slow_mode,created_at,updated_at,legacy_created_by,legacy_payload)
select
  (s.legacy_payload->>'group_id')::uuid,
  coalesce(nullif(s.legacy_payload->>'name',''),'Groupe importé'),
  coalesce(s.legacy_payload->>'description',''),
  case when nullif(s.legacy_payload->>'parent_group_id','') is null then null else (s.legacy_payload->>'parent_group_id')::uuid end,
  'fb5a8457-cfef-4c0d-a1d6-5f2fbda68a59'::uuid,
  coalesce(nullif(s.legacy_payload->>'status',''),'ACTIVE'),
  coalesce(s.legacy_payload->>'rules',''),
  coalesce(nullif(s.legacy_payload->>'post_mode',''),'ALL'),
  coalesce((s.legacy_payload->>'allow_files')::boolean,true),
  coalesce((nullif(s.legacy_payload->>'slow_mode','')::numeric)::integer,0),
  coalesce((s.legacy_payload->>'created_at')::timestamptz,now()),
  now(),
  s.legacy_payload->>'created_by',
  s.legacy_payload
from public.groups s
where nullif(s.legacy_payload->>'group_id','') is not null
on conflict (id) do nothing;

-- Expected initial result: 214 core_groups. Verify before importing dependent
-- memberships/posts; their original user IDs must first be linked to Auth IDs.
