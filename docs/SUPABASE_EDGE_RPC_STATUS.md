# GLOBAL BIPOCA ALLIANCES — Supabase Edge RPC backend

## Deployed service

- Supabase project: `snqrxllemmnbypkilsbl` (EU West).
- Edge Function: `rpc`.
- Endpoint: `https://snqrxllemmnbypkilsbl.supabase.co/functions/v1/rpc`.
- Current deployed version: 6.
- Function gateway JWT verification is disabled intentionally so unauthenticated email OTP and password sign-in requests can reach the handler. Every protected request must provide a Supabase access token; the handler validates it with `auth.getUser(token)` before dispatch.
- No service-role key is sent to the browser. Data access uses the publishable/anon key plus the caller's bearer token and database RLS.

## Implemented RPC groups

- Authentication: `startEmailVerification`, `verifyEmailCode`, `loginWithPassword`, `logout`, `registerAccount`, `changePassword`, `setNewPassword`.
- Account and profile: `getAppState`, `getMyProfile`, `updateProfile`.
- Groups and feed: `getPublicGroups`, `requestGroupAccess`, `joinGroup`, `leaveGroup`, `getGroupFeed`, `createGroupPost`, `toggleReaction`, `createGroup`, `reviewGroupAccessRequest`.
- Messaging and notifications: `getDirectory`, `getConversations`, `startConversation`, `getDirectMessages`, `sendDirectMessage`, `sendAdminMessage`, `getMyAdminMessages`, `replyAdminMessage`, `getNotifications`, `markNotificationsRead`, `unreadCount`, `createMeeting`, `getMeetings`, `endMeeting`, `startCall`, `respondCall`, `pollNews`.
- Community: `createPoll`, `getPolls`, `votePoll`, `closePoll`, `createOpportunity`, `getOpportunities`, `closeOpportunity`, `reviewOpportunity`.
- Events: `createEvent`, `getEvents`, `rsvpEvent`, `cancelEvent`, `getEventAttendees`.
- Platform administration: `setUserStatus`, `setAdmin`. These delegate to database functions that enforce administrator authorization.

The legacy registry contains substantially more actions than this implementation. Unsupported actions return an explicit `RPC non migrée` error; they are not silently stubbed.

## Legacy data status

- The 214 legacy groups are present in `core_groups`.
- One verified Supabase Auth identity was matched uniquely to one legacy user record.
- 214 memberships for that identity were copied into `core_memberships`.
- 15 of its legacy posts were copied into `core_posts`, with their legacy IDs retained for idempotency.
- The full staging tables remain intact. 31 legacy posts are still in staging because their authors are not yet linked to verified Auth identities and/or their groups are not available in the normalized group table.
- The registration function now imports a user's memberships and eligible legacy posts only after that user has verified their email and completed registration. Legacy identity linking is done inside this trusted registration function, not by a user-editable profile trigger.

## Not yet production-complete

- The frontend adapter still needs to call this Supabase Function endpoint and store/refresh Supabase Auth tokens. The currently published static HTML still targets `/api/rpc`, which GitHub Pages cannot host.
- Legacy attachments, avatars/covers, private conversation history and media storage have not been fully imported.
- Several legacy RPC actions remain unimplemented, including group administration extras, moderation/reporting, surveys, volunteering hours, certificates, resources, backup, and community workflow features.
- The endpoint has been deployed, but a full browser end-to-end test (OTP, sign-in, profile, groups, messaging, admin) has not yet been completed.
- Before production, restrict CORS to the final site origin, enable leaked-password protection, review remaining SECURITY DEFINER warnings individually, and run two-account RLS/authorization tests.

Do not remove staging tables or the original Apps Script/Spreadsheet until parity and rollback tests pass.
