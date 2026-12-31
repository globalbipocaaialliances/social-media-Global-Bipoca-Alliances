# Global Bipoca Alliances — état de migration

## Protection de la production
Travail effectué sur la branche isolée `migration-foundation-20261230`. La branche `main`, l'interface historique et Google Apps Script n'ont pas été remplacés. Le pont `migration/frontend_rpc_adapter.js` conserve Apps Script par défaut ; le mode Supabase doit être activé explicitement.

## Fondations ajoutées
- Next.js App Router, TypeScript et client Supabase SSR.
- Routes `/api/health` et `/api/rpc`.
- Schéma relationnel initial pour profils, groupes, adhésions, demandes d'accès, publications et réactions.
- RLS sur les tables relationnelles et règles de permissions spécifiques.
- Déclencheur de création du profil à la création d'un utilisateur Supabase Auth.
- Workflow GitHub Actions pour vérifier TypeScript et le build.

## Actions RPC partiellement migrées
Le routeur comprend actuellement les actions suivantes :
- `getMyProfile`, `updateProfile`
- `getPublicGroups`, `requestGroupAccess`, `joinGroup`, `leaveGroup`
- `getGroupFeed`, `createGroupPost`, `toggleReaction`
- `createGroup`, `reviewGroupAccessRequest`
- `getDirectory`, `getConversations`, `startConversation`, `getDirectMessages`, `sendDirectMessage`
- `sendAdminMessage`, `getMyAdminMessages`, `replyAdminMessage`
- `getNotifications`, `markNotificationsRead`, `unreadCount`, `pollNews`
- `createMeeting`, `getMeetings`, `endMeeting`, `startCall`, `respondCall`

Limites connues :
- Les pièces jointes de publications ne sont pas encore prises en charge par la nouvelle route.
- Les notifications et journaux d'audit correspondants ne sont pas encore portés.
- La création de compte, la vérification e-mail, la connexion et la récupération de mot de passe doivent être migrées vers Supabase Auth avant toute bascule d'authentification.
- La promotion initiale d'un compte en administrateur doit être réalisée de manière contrôlée dans Supabase, jamais depuis le navigateur.
- Les identifiants de groupe historiques et les nouveaux UUID ne sont pas encore reliés par une migration de données.

## Messagerie et notifications — limites
- Les messages privés sont stockés dans des tables distinctes avec participants explicites et RLS.
- Les conversations privées ne peuvent pas être rejointes librement ; l’ajout d’un participant est limité à l’invitation depuis un participant autorisé.
- Les notifications inter-comptes passent par une fonction SQL SECURITY DEFINER qui vérifie le contexte de l’événement.
- Les pièces jointes de messages privés ne sont pas encore migrées.
- Les profils des autres membres sont lus via une vue limitée aux champs publics ; les numéros WhatsApp, dates de naissance et autres champs privés ne sont pas exposés par cette vue.
- Les appels et réunions ouvrent Jitsi Meet ; aucun média temps réel propriétaire n’a été migré.
- Les inscriptions aux événements utilisent une fonction SQL atomique qui vérifie la capacité avant d’accepter une place.
- Les anciennes conversations et messages ne sont pas encore importés ; la parité des identifiants historiques reste à faire.
- Les anciens sondages, votes, opportunités, événements et inscriptions ne sont pas encore importés.

## Sécurité
- Le jeton Apps Script historique n'est jamais considéré comme une preuve d'identité Supabase.
- Aucune clé `service_role`, aucun mot de passe, hash, token ou secret dans le dépôt.
- Les tables staging `legacy_payload` restent séparées des nouvelles tables relationnelles.
- Les anciennes sessions et challenges ne doivent pas être importés dans Supabase Auth.
- Le dépôt doit rester privé car les scripts d'import peuvent contenir des données personnelles.

## Vérifications restant à faire
- Confirmer la réussite du workflow GitHub Actions et du build Vercel.
- Configurer les variables Supabase côté Vercel, sans exposer de clé secrète.
- Créer et tester un compte Supabase Auth.
- Tester les règles RLS avec des comptes membre et administrateur.
- Comparer les retours RPC avec l'interface historique.
- Migrer les fonctionnalités restantes par lots, avec tests de non-régression.

Ne pas fusionner cette branche dans `main` et ne pas activer le mode Supabase dans l'interface de production tant que les tests de parité et le plan de retour arrière ne sont pas validés.
