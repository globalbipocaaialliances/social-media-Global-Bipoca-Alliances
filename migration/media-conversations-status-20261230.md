# Migration media and messaging status — 2026-12-30

## Work completed in Supabase

- Added nullable `core_profiles.avatar_storage_path` and `cover_storage_path`.
- Added `core_profiles.legacy_avatar_file_id` and `legacy_cover_file_id` so original Drive references can be retained during reconciliation.
- Created a Storage policy on the private `bipoca-avatars` bucket that restricts authenticated users to objects under their own Auth UID folder.
- Verified the four profile-media columns exist and the Storage policy exists.
- The `bipoca-avatars` and `bipoca-media` buckets are private.

## Legacy data discovered

- 10 legacy users in `public.users`.
- 4 legacy user rows contain a non-empty `avatar_file_id`.
- No legacy cover field/value was found in the imported user payload fields checked. The original Apps Script schema includes `avatar_data` and `avatar_file_id`, but no cover-photo column.
- 46 legacy rows in `public.posts`; 20 have a group reference and 26 have a conversation reference.
- 10 legacy conversation records in `public.conversations`.
- 13 legacy attachment references in `public.attachments`, with Google Drive file IDs.
- 0 objects currently exist in Supabase Storage.
- The normalized tables `core_posts`, `core_conversations`, `core_direct_messages`, and `core_conversation_participants` are still empty.

## Why media and messages have not been copied yet

The imported staging rows contain Google Drive file IDs, not the file bytes. No Google Drive connector or Drive download authorization is currently available in this migration session, so the original photos and attachments cannot be fetched or copied. Do not fabricate replacement files or mark them as migrated.

The 10 legacy accounts are not yet securely linked to Supabase Auth identities. Since normalized posts, messages, and conversation participants require real Auth UUIDs, assigning them to the administrator or guessing the mapping would corrupt authorship and expose private conversations. Keep the staging records unchanged until each legacy account is securely claimed and mapped.

## Required next steps

1. Connect/authorize the Google Drive source that owns the legacy media folder, then fetch each original file by its recorded Drive file ID.
2. Reconcile each legacy user ID to a verified Supabase Auth UUID. Do not migrate passwords or password hashes into client-accessible tables.
3. Upload avatars and attachment bytes to the private Storage buckets; record the exact Storage paths and verify checksums and object counts.
4. Import the 20 group posts with their original group, author, timestamps, parent links, status, and attachment relations.
5. Parse and validate the 10 conversation participant records, then import the 26 conversation-linked message rows into the normalized conversation/message tables with original sender attribution and timestamps.
6. Run privacy/RLS tests proving only conversation participants can read messages and only authorized group members can read group content.
7. Keep legacy staging data until reconciliation and validation are complete.

## Safety

No legacy staging rows were deleted or overwritten. No account was linked to another user's history. No passwords, password hashes, or private message bodies were exposed in this report.
