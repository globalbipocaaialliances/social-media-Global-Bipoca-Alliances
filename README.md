# Global Bipoca Alliances — migration kit

## What is preserved
- `legacy/frontend_original.html` is the exact supplied HTML/CSS/JavaScript frontend. It has not been redesigned or overwritten.
- `legacy/backend_apps_script_original.gs` is the exact supplied Google Apps Script backend.
- The original visual system, page layout, responsive rules and frontend interactions remain available as the migration reference.

## Supabase status
Project: `snqrxllemmnbypkilsbl` (EU West, PostgreSQL 17).

An additive compatibility/staging schema was applied to Supabase. It creates 39 `public` tables with `legacy_id` and `legacy_payload` JSONB, enables RLS on each, and creates private `bipoca-media` / `bipoca-avatars` buckets. No existing rows or tables were dropped. Current table count was verified after applying the migration.

**Important:** this is a safe landing/staging layer, not the final normalized production schema and not yet a working replacement for the Apps Script API. RLS is enabled and no client policies are added, so browser clients cannot read/write these staging tables directly.

## Workbook data export
`migration/20261230_import_workbook_staging.sql` contains an idempotent import from the supplied workbook:
- 1,389 records across the business tables (including 10 user records, 214 groups, 443 memberships, 46 posts and 549 audit records).
- Password hashes, active sessions, email challenges and avatar base64 payloads are excluded. The old password hash depends on the Apps Script `AUTH_HASH_SECRET`, which is not present in the workbook; do not copy those hashes into Supabase Auth. Users will need a secure email verification/password reset flow during cutover.
- The import SQL is generated for the staging tables and has not been run yet.

## Frontend compatibility plan
The original page currently calls `google.script.run...api(TOKEN, action, args)`. This is the main migration seam. Do not replace the original frontend until a compatibility RPC endpoint implements the same action names and response shapes. Recommended sequence:
1. Keep the current Apps Script deployment live.
2. Implement a Next.js `/api/rpc` compatibility layer and Supabase-backed services for every action registered in `api()` and `extraActions_()`.
3. Change only the small `rpc()` adapter in a copied frontend after parity tests pass; keep all existing markup, styles, translations and interaction handlers.
4. Validate auth, group membership/requests, feeds, messaging, moderation, notifications, calls, events, surveys, volunteering, certificates, resources and admin workflows.
5. Run a read-only comparison and then a controlled data delta import.
6. Cut over DNS/deployment only after end-to-end acceptance. Keep the original Apps Script and spreadsheet as rollback sources until the new system is verified.

## Important limitations of this session
- GitHub integration was connected but exposed no repositories, so no repository could be inspected or updated.
- Vercel integration was installed, but no Vercel action tools were exposed in this session; no deployment was made.
- The source spreadsheet export is a snapshot. Before cutover, export a final delta while writes are paused or use a repeatable synchronization process to avoid missing new activity.
- The original frontend is a 2.3 MB file. Preserve it as a source asset; do not rebuild the UI from scratch.

## Apply the workbook import
After confirming the staging schema is present, run the SQL file in the Supabase SQL editor or through a controlled migration process. Review the generated SQL before execution. It is idempotent by `legacy_id`.


## Action inventory and frontend bridge
- `migration/legacy_action_inventory.json` lists the action names called by the existing frontend and registered by the Apps Script backend.
- `migration/frontend_rpc_adapter.js` contains the isolated replacement for the existing `rpc()` transport function. It is intentionally not inserted into the original frontend yet.
- `migration/source_integrity.json` records SHA-256 hashes and byte sizes of the preserved source files.
- The original frontend remains untouched. The adapter must only be activated after the replacement `/api/rpc` implements and passes compatibility tests for the complete action registry.


## Audit de migration (30 décembre 2026)

Un audit de parité entre le backend Apps Script d'origine et la route Next.js est disponible dans [`migration/audit-backend-parity-20261230.md`](migration/audit-backend-parity-20261230.md). Il identifie les actions non migrées, les lacunes fonctionnelles et les conditions bloquantes avant bascule DNS. Le statut actuel est **NO-GO** pour la production.


## État opérationnel vérifié — 30 décembre 2026

Les paragraphes historiques ci-dessus décrivent l'état initial du kit et ne doivent pas être interprétés comme l'état actuel des intégrations.

- Dépôt GitHub accessible et branche de migration active : `migration-foundation-20261230`.
- Le point d'entrée RPC et les modules Next.js sont présents, mais la parité complète avec Apps Script n'est pas atteinte. Voir l'audit de parité.
- Dernière amélioration : `getAdminData` lit désormais les messages d'administration migrés et calcule le nombre de publications actives à partir de `core_admin_messages` et `core_posts`. Les rapports et heures bénévoles restent en attente de normalisation.
- Un workflow GitHub Actions de contrôle TypeScript/build a été ajouté. Son résultat doit être vérifié avant toute promotion.
- Supabase est accessible. La clé publishable doit être configurée comme variable Vercel `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`; aucune clé `service_role` ne doit être exposée au navigateur.
- Aucun projet Vercel lié à ce dépôt n'a été trouvé dans l'équipe au moment de la vérification. Aucun déploiement ni changement DNS n'est donc confirmé.
- Les tables historiques de staging restent séparées des tables normalisées `core_*`. Ne pas supprimer ni écraser les données historiques.
- Décision : **ne pas basculer le DNS** tant que l'import contrôlé, la migration des actions manquantes, les tests fonctionnels, les variables Vercel et une prévisualisation vérifiée ne sont pas terminés.


## Avancement de l'import normalisé — 30 décembre 2026

- L'instantané historique est bien présent dans les tables de staging Supabase : 10 utilisateurs, 214 groupes, 443 adhésions, 46 publications et 549 lignes d'audit (comptages initiaux vérifiés).
- Une première importation additive et idempotente a transféré les **214 groupes** vers `core_groups`. Les 214 identifiants du créateur d'origine et les charges JSONB source sont conservés dans `legacy_created_by` et `legacy_payload`.
- L'import attribue provisoirement `created_by` au compte administrateur principal uniquement pour satisfaire le modèle actuel; il ne prétend pas que cet administrateur a créé les groupes. Les créateurs d'origine devront être rapprochés après création/validation de leurs comptes Supabase Auth.
- Les adhésions et publications ne sont pas encore importées : les identifiants historiques de leurs auteurs/membres ne correspondent pas à des comptes Supabase Auth existants (un seul profil Auth est actuellement présent). Ne pas créer de profils fictifs ni attribuer ces actions au compte administrateur.
- La migration SQL correspondante est versionnée dans `supabase/migrations/20261230010000_import_legacy_groups.sql`.
- Le contrôle GitHub Actions du commit précédent a réussi : `tsc --noEmit` et `next build`.
- Vercel ne peut pas encore lier le dépôt : l'API a explicitement demandé l'installation de l'intégration GitHub dans l'équipe Vercel. Aucun projet de cette équipe n'est lié à ce dépôt.
