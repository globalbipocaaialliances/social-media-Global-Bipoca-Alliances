# Matrice de parité — frontend historique

Cette matrice est générée à partir de l'inventaire des appels RPC littéraux du frontend source et du registre de routes de la nouvelle API.

## État au 30 décembre 2026

- Appels RPC repérés dans le frontend : **138**.
- Actions autorisées par la route RPC actuelle : **41**.
- Actions encore absentes de la route RPC : **98**.
- Une action marquée présente n'est pas déclarée validée en production : elle doit encore passer des tests fonctionnels avec un compte et des données de test.
- L'interface historique appelle aujourd'hui `google.script.run`. Le pont Supabase existe, mais il ne faut pas activer le mode Supabase globalement tant que les actions d'authentification, d'invitation et toutes les fonctions utilisées par l'écran courant ne sont pas migrées.

## Appels et état

| Action frontend | État |
|---|---|
| `acceptInvite` | À migrer |
| `ackCommunityAnnouncement` | À migrer |
| `addBlockedContact` | À migrer |
| `addResource` | À migrer |
| `adminLogHours` | À migrer |
| `adminRemoveAvatar` | À migrer |
| `adminRemovePost` | À migrer |
| `archiveGroup` | À migrer |
| `askAssistant` | À migrer |
| `backupNow` | À migrer |
| `blockMember` | À migrer |
| `cancelCommunityPost` | À migrer |
| `cancelEvent` | Présent dans la couche RPC (à tester en bout en bout) |
| `changePassword` | À migrer |
| `closeOpportunity` | Présent dans la couche RPC (à tester en bout en bout) |
| `closePoll` | Présent dans la couche RPC (à tester en bout en bout) |
| `closeSurvey` | À migrer |
| `communityAI` | À migrer |
| `communityDocuments` | À migrer |
| `communityHome` | À migrer |
| `communityMediaSearch` | À migrer |
| `communityReaders` | À migrer |
| `communityScheduled` | À migrer |
| `communityStatusFile` | À migrer |
| `communityStatuses` | À migrer |
| `communitySummary` | À migrer |
| `communityTasks` | À migrer |
| `communityTyping` | À migrer |
| `createAnnouncement` | À migrer |
| `createEvent` | Présent dans la couche RPC (à tester en bout en bout) |
| `createGroup` | Présent dans la couche RPC (à tester en bout en bout) |
| `createGroupPost` | Présent dans la couche RPC (à tester en bout en bout) |
| `createInvite` | À migrer |
| `createMeeting` | Présent dans la couche RPC (à tester en bout en bout) |
| `createOpportunity` | Présent dans la couche RPC (à tester en bout en bout) |
| `createPoll` | Présent dans la couche RPC (à tester en bout en bout) |
| `createSurvey` | À migrer |
| `deleteAnnouncement` | À migrer |
| `deleteMyAccount` | À migrer |
| `deleteOwnPost` | À migrer |
| `deleteResource` | À migrer |
| `editCommunityTask` | À migrer |
| `editPost` | À migrer |
| `endMeeting` | Présent dans la couche RPC (à tester en bout en bout) |
| `exportMyData` | À migrer |
| `generateCertificate` | À migrer |
| `getAdminData` | À migrer |
| `getAnnouncements` | À migrer |
| `getAppState` | À migrer |
| `getAttachmentData` | À migrer |
| `getAuditLog` | À migrer |
| `getAvatars` | À migrer |
| `getBackups` | À migrer |
| `getBadges` | À migrer |
| `getBannerTranslations` | À migrer |
| `getBlocked` | À migrer |
| `getConversations` | Présent dans la couche RPC (à tester en bout en bout) |
| `getDirectMessages` | Présent dans la couche RPC (à tester en bout en bout) |
| `getDirectory` | Présent dans la couche RPC (à tester en bout en bout) |
| `getEventAttendees` | Présent dans la couche RPC (à tester en bout en bout) |
| `getEvents` | Présent dans la couche RPC (à tester en bout en bout) |
| `getFavorites` | À migrer |
| `getGroupAccessRequests` | À migrer |
| `getGroupFeed` | Présent dans la couche RPC (à tester en bout en bout) |
| `getGroupInfo` | À migrer |
| `getImpact` | À migrer |
| `getLeaderboard` | À migrer |
| `getMatches` | À migrer |
| `getMeetings` | Présent dans la couche RPC (à tester en bout en bout) |
| `getMemberCard` | À migrer |
| `getMyAdminMessages` | Présent dans la couche RPC (à tester en bout en bout) |
| `getMyHours` | À migrer |
| `getMyProfile` | Présent dans la couche RPC (à tester en bout en bout) |
| `getMySessions` | À migrer |
| `getNotifications` | Présent dans la couche RPC (à tester en bout en bout) |
| `getOpportunities` | Présent dans la couche RPC (à tester en bout en bout) |
| `getPolls` | Présent dans la couche RPC (à tester en bout en bout) |
| `getPublicGroups` | Présent dans la couche RPC (à tester en bout en bout) |
| `getPublicInfo` | À migrer |
| `getResourceFile` | À migrer |
| `getResources` | À migrer |
| `getSiteSettings` | À migrer |
| `getSupportInfo` | À migrer |
| `getSurveyResults` | À migrer |
| `getSurveys` | À migrer |
| `labelSession` | À migrer |
| `leaveGroup` | Présent dans la couche RPC (à tester en bout en bout) |
| `logHours` | À migrer |
| `loginWithPassword` | À migrer |
| `logout` | À migrer |
| `markNotificationsRead` | Présent dans la couche RPC (à tester en bout en bout) |
| `pinPost` | À migrer |
| `pollNews` | Présent dans la couche RPC (à tester en bout en bout) |
| `registerAccount` | À migrer |
| `removeAvatar` | À migrer |
| `removeBlockedContact` | À migrer |
| `removeCommunityStatus` | À migrer |
| `removeMember` | À migrer |
| `replyAdminMessage` | Présent dans la couche RPC (à tester en bout en bout) |
| `reportPost` | À migrer |
| `requestGroupAccess` | Présent dans la couche RPC (à tester en bout en bout) |
| `respondCall` | Présent dans la couche RPC (à tester en bout en bout) |
| `reviewGroupAccessRequest` | Présent dans la couche RPC (à tester en bout en bout) |
| `reviewGroupMediaPost` | À migrer |
| `reviewHours` | À migrer |
| `reviewOpportunity` | Présent dans la couche RPC (à tester en bout en bout) |
| `reviewReport` | À migrer |
| `revokeSession` | À migrer |
| `rsvpEvent` | Présent dans la couche RPC (à tester en bout en bout) |
| `saveCommunityStatus` | À migrer |
| `saveCommunityTask` | À migrer |
| `saveSiteSettings` | À migrer |
| `scheduleCommunityPost` | À migrer |
| `searchAll` | À migrer |
| `searchMembers` | À migrer |
| `sendAdminMessage` | Présent dans la couche RPC (à tester en bout en bout) |
| `sendDirectMessage` | Présent dans la couche RPC (à tester en bout en bout) |
| `setAdmin` | À migrer |
| `setAvatar` | À migrer |
| `setGroupMute` | À migrer |
| `setNewPassword` | À migrer |
| `setUserStatus` | À migrer |
| `startCall` | Présent dans la couche RPC (à tester en bout en bout) |
| `startConversation` | Présent dans la couche RPC (à tester en bout en bout) |
| `startEmailVerification` | À migrer |
| `submitSurvey` | À migrer |
| `toggleFavorite` | À migrer |
| `toggleReaction` | Présent dans la couche RPC (à tester en bout en bout) |
| `translateText` | À migrer |
| `unblockMember` | À migrer |
| `unreadCount` | Présent dans la couche RPC (à tester en bout en bout) |
| `updateCommunityTask` | À migrer |
| `updateGroup` | À migrer |
| `updateProfile` | Présent dans la couche RPC (à tester en bout en bout) |
| `verifyCertificate` | À migrer |
| `verifyEmailCode` | À migrer |
| `votePoll` | Présent dans la couche RPC (à tester en bout en bout) |
| `warnUser` | À migrer |

## Conditions avant bascule complète

1. Remplacer le flux d'authentification historique par Supabase Auth sans réutiliser les anciens jetons de navigateur.
2. Migrer les inscriptions sur invitation, la création et l'acceptation des invitations, les rôles et l'activation des comptes.
3. Migrer les fonctions de profil, groupes, publications, médias, messagerie, administration, appels, événements, sondages, opportunités, ressources, heures et certificats.
4. Réconcilier les signatures des appels et les structures de données attendues par le HTML historique.
5. Tester les permissions RLS avec des comptes membre, gestionnaire et administrateur.
6. Importer les données historiques après validation du mapping et des volumes, sans migrer les anciens mots de passe ni sessions.
7. Effectuer une recette visuelle et fonctionnelle sur mobile et desktop avant d'autoriser le basculement.

## Règle de sécurité

Ne pas basculer `GB_RPC_MODE` sur `supabase` globalement tant que la parité de l'écran et les actions RPC correspondantes ne sont pas démontrées. Garder l'application Apps Script existante en service jusqu'à validation de remplacement; cette précaution n'implique aucune dépendance Apps Script dans la nouvelle architecture.
