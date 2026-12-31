# GLOBAL BIPOCA ALLIANCES — audit de parité Apps Script → Supabase
Date de vérification : 2026-12-30
Branche auditée : `migration-foundation-20261230`

## Conclusion

**Migration fonctionnelle incomplète — ne pas basculer le DNS / ne pas remplacer l'application Apps Script en production.**

Le backend historique déclare 142 actions RPC (registre `api()`, `extraActions_()`, plus les deux fonctions d'interface). La route Next.js n'autorise actuellement que 50 noms dans sa liste `MIGRATED`. La liste blanche n'est pas une preuve de parité : chaque action doit aussi avoir un traitement réel, des autorisations serveur et un test de compatibilité des formes de réponse.

## Vérifications réalisées

- Source Apps Script historique : `backend_apps_script_original.gs` (1 687 lignes), retrouvée dans les fichiers de migration fournis.
- Route actuelle : `app/api/rpc/route.ts`.
- Modules présents : `lib/rpc/community.ts`, `lib/rpc/events.ts`, `lib/rpc/messaging.ts`.
- Client Supabase serveur : `lib/supabase/server.ts`.
- Projet Supabase : `snqrxllemmnbypkilsbl`.
- Le compte `tristanlutombo38@gmail.com` existe dans Supabase Auth, son e-mail est confirmé et un mot de passe est déjà défini. Cette vérification ne révèle ni ne valide la valeur du mot de passe communiquée dans le chat.
- Le profil correspondant existe dans `core_profiles`, est `ACTIVE` et possède `platform_role = ADMIN`.
- Les tables normalisées `core_groups` et `core_posts` sont actuellement vides. Les données historiques sont présentes dans les tables de compatibilité/staging (par exemple 214 groupes, 443 adhésions, 46 publications et 549 entrées d'audit dans l'instantané initial). Elles ne sont pas encore transférées dans les tables normalisées.
- Les 39 tables de staging ont RLS activé sans politiques : c'est une fermeture par défaut cohérente pour un stockage réservé au serveur, mais elles ne sont pas une API directement utilisable par le navigateur.
- Le contrôle Supabase signale également une vue `core_public_profiles` SECURITY DEFINER (erreur de sécurité) et des fonctions SECURITY DEFINER exécutables par `authenticated` (avertissements à examiner individuellement). Ne pas désactiver ces protections en bloc : certaines fonctions ont besoin d'un contrôle serveur et doivent être auditées fonction par fonction.
- Vercel ne retourne aucun projet lié à ce dépôt/à cette branche via l'intégration actuelle ; aucun déploiement de cette branche ne peut être confirmé par ce contrôle.

## Actions autorisées par la route actuelle

- `getAppState`
- `getAdminData`
- `setAdmin`
- `startEmailVerification`
- `verifyEmailCode`
- `loginWithPassword`
- `logout`
- `changePassword`
- `setNewPassword`
- `getMyProfile`
- `updateProfile`
- `getPublicGroups`
- `requestGroupAccess`
- `joinGroup`
- `leaveGroup`
- `getGroupFeed`
- `createGroupPost`
- `toggleReaction`
- `createGroup`
- `reviewGroupAccessRequest`
- `getDirectory`
- `getConversations`
- `startConversation`
- `getDirectMessages`
- `sendDirectMessage`
- `sendAdminMessage`
- `getMyAdminMessages`
- `replyAdminMessage`
- `getNotifications`
- `markNotificationsRead`
- `unreadCount`
- `createMeeting`
- `getMeetings`
- `endMeeting`
- `startCall`
- `respondCall`
- `pollNews`
- `createPoll`
- `getPolls`
- `votePoll`
- `closePoll`
- `createOpportunity`
- `getOpportunities`
- `closeOpportunity`
- `reviewOpportunity`
- `createEvent`
- `getEvents`
- `rsvpEvent`
- `cancelEvent`
- `getEventAttendees`

## Actions historiques non encore migrées vers la route Next.js

- `registerAccount`
- `acceptInvite`
- `getGroupAccessRequests`
- `editPost`
- `getAttachmentData`
- `reportPost`
- `createInvite`
- `adminRemovePost`
- `reviewGroupMediaPost`
- `setUserStatus`
- `addBlockedContact`
- `removeBlockedContact`
- `reviewReport`
- `updateGroup`
- `archiveGroup`
- `getGroupMembers`
- `removeMember`
- `setAvatar`
- `removeAvatar`
- `adminRemoveAvatar`
- `getAvatars`
- `askAssistant`
- `createAnnouncement`
- `getAnnouncements`
- `deleteAnnouncement`
- `getSupportInfo`
- `searchMembers`
- `blockMember`
- `unblockMember`
- `getBlocked`
- `deleteOwnPost`
- `getGroupInfo`
- `setGroupMute`
- `getMySessions`
- `revokeSession`
- `labelSession`
- `exportMyData`
- `deleteMyAccount`
- `getAuditLog`
- `getBadges`
- `getLeaderboard`
- `pinPost`
- `toggleFavorite`
- `getFavorites`
- `searchAll`
- `translateText`
- `getPublicInfo`
- `getImpact`
- `getSiteSettings`
- `saveSiteSettings`
- `logHours`
- `adminLogHours`
- `getMyHours`
- `reviewHours`
- `generateCertificate`
- `verifyCertificate`
- `addResource`
- `getResources`
- `getResourceFile`
- `deleteResource`
- `backupNow`
- `getBackups`
- `getMatches`
- `createSurvey`
- `getSurveys`
- `submitSurvey`
- `getSurveyResults`
- `closeSurvey`
- `warnUser`
- `getWarnings`
- `clearWarnings`
- `communityHome`
- `communityTasks`
- `saveCommunityTask`
- `updateCommunityTask`
- `editCommunityTask`
- `communityStatuses`
- `saveCommunityStatus`
- `communitySummary`
- `communityAI`
- `communityMediaSearch`
- `communityStatusFile`
- `removeCommunityStatus`
- `scheduleCommunityPost`
- `communityScheduled`
- `cancelCommunityPost`
- `communityTyping`
- `communityReaders`
- `ackCommunityAnnouncement`
- `communityDocuments`
- `getMemberCard`
- `getBannerTranslations`

## Lacunes fonctionnelles confirmées dans le code

1. **Administration** — `getAdminData` renvoie encore des tableaux vides pour `adminMessages`, `reports` et `pendingHours`; les statistiques de publications et signalements sont codées à zéro. Les actions de gestion des membres, groupes, médias, signalements, paramètres, journaux, avertissements et sessions historiques ne sont pas toutes implémentées.
2. **Médias et pièces jointes** — `createGroupPost` et `sendDirectMessage` rejettent explicitement les pièces jointes. Les anciennes actions de lecture/téléchargement, avatars, ressources et médias de communauté ne sont pas migrées.
3. **Données historiques** — le schéma staging en JSONB n'est pas le schéma métier normalisé. Les lignes staging doivent être mappées et importées dans les tables `core_*` avant que l'application migrée puisse retrouver les groupes et publications existants.
4. **Fonctionnalités communautaires avancées** — tâches, statuts éphémères, messages programmés, indicateurs de saisie/lecture, documents, IA, annonces, sondages et enquêtes nécessitent leurs services, schémas, contrôles d'accès et tests.
5. **Bénévolat et impact** — heures, validation, attestations/certificats, badges, classement et indicateurs d'impact ne sont pas migrés.
6. **Auth et compatibilité** — le flux utilise Supabase Auth et des cookies serveur, pas l'ancien jeton Apps Script. Il faut tester l'OTP, le mot de passe, l'inscription sur invitation et les formes de réponse du frontend historique sur un environnement de test.

## Gestion des administrateurs

La fonction SQL `core_set_platform_admin(uuid, boolean)` vérifie `auth.uid()`, exige un administrateur actif, interdit l'auto-rétrogradation et protège l'adresse administrateur principale inscrite dans la liste blanche privée. Le compte principal observé est administrateur. Cette fonction doit rester la seule voie de promotion/rétrogradation globale. La création d'un deuxième administrateur n'a pas été effectuée car aucun utilisateur cible n'a été désigné.

## Correctifs à effectuer avant mise en production

- Migrer toutes les actions listées ci-dessus, sans remplacer les réponses attendues par des tableaux vides ou des valeurs factices.
- Importer les données de staging vers les tables normalisées avec correspondance stable des identifiants et vérifications de comptage.
- Migrer les pièces jointes vers Supabase Storage privé, avec politiques de stockage et URL signées.
- Corriger la vue SECURITY DEFINER après inspection de ses dépendances, idéalement en `security_invoker = true` si compatible.
- Auditer les permissions EXECUTE des fonctions SECURITY DEFINER ; retirer l'accès direct aux fonctions internes sensibles et les appeler uniquement via des chemins serveur autorisés.
- Ajouter des tests contractuels comparant chaque action historique aux résultats du nouvel endpoint.
- Configurer/lier le projet Vercel au dépôt, lancer une Preview et tester les parcours de bout en bout.
- Garder Apps Script et Sheets disponibles comme solution de retour arrière jusqu'à validation complète.

## Décision de déploiement

**NO-GO** pour le basculement DNS et la mise en production. Le frontend historique ne doit pas être déclaré compatible tant que les actions manquantes, l'import des données, les médias et les tests de bout en bout ne sont pas terminés.


## Mise à jour après l'audit initial — 30 décembre 2026

- Le tableau de bord admin a été partiellement corrigé : messages admin et total des publications actives sont lus dans les tables normalisées. Les rapports et heures bénévoles ne sont toujours pas migrés.
- Les 214 groupes du staging ont été importés dans `core_groups`, avec conservation de `legacy_created_by` et du JSONB source. L'identité du créateur reste à rapprocher; le compte admin est utilisé provisoirement comme créateur technique pour satisfaire la contrainte non nullable.
- Le staging contient toujours 443 adhésions et 46 publications, mais elles ne peuvent pas être importées correctement tant que les utilisateurs historiques ne disposent pas de comptes Supabase Auth correspondants. Le projet ne contient actuellement qu'un profil Auth confirmé.
- Le workflow CI a été exécuté avec succès sur le commit `b9e8b32cd8a2397b413ceb4c29787622431ed67b` (TypeScript et build Next.js).
- La création/lien Vercel reste bloquée : l'intégration GitHub doit être installée dans l'équipe Vercel. Aucun déploiement n'a été lancé.
- Les actions historiques manquantes ne sont pas toutes implémentées. Le statut de production reste **NO-GO**.
