# Migration du code historique — état de référence

Date de référence : 30 décembre 2026.

## Sources examinées

Les deux fichiers les plus récents fournis ont été examinés :
- `Global Bipoca Alliances code GS du 30 decembre 2026 à 11h 41(1).docx` — backend Apps Script, environ 138 k caractères de code extraits.
- `doctype html bipoca alliance code html du 30 décembre 2026 à 11h 43(1).docx` — frontend HTML/CSS/JavaScript, environ 2,32 millions de caractères extraits.

Les versions TXT antérieures ont également été comparées. Les sources DOCX horodatées plus tard sont la référence à utiliser pour la migration.

## Adaptation effectuée dans cette branche

Le fichier `migration/frontend_rpc_adapter.js` a été remplacé par un pont de compatibilité qui :
- envoie les appels RPC vers `POST /api/rpc` avec les cookies de session same-origin ;
- expose une compatibilité de forme avec `google.script.run.withSuccessHandler(...).withFailureHandler(...).api(...)` pour faciliter la reprise du JavaScript historique ;
- ignore complètement l'ancien jeton local `TOKEN` ;
- n'effectue aucun appel à Google Apps Script et ne prévoit aucun repli vers Apps Script ;
- expose aussi `window.gbRpc(name, args)` pour les nouveaux modules.

**Important :** ce pont n'est pas encore chargé par la page d'accueil Next.js et le HTML historique complet n'est pas encore installé comme page active. Il prépare la couche d'adaptation ; il ne prétend pas que la migration de l'interface est terminée.

## Éléments du frontend historique à préserver

Le code HTML contient déjà :
- le carrousel de bannières avec images intégrées en base64 et visuels externes, titres, descriptions, crédits, indicateurs et rotation automatique ;
- l'horodatage local actualisé chaque seconde avec fuseau horaire et choix de locale ;
- le thème clair/sombre/automatique et le réglage de luminosité de 60 à 120 % ;
- le verrouillage local par PIN, le verrouillage manuel et le verrouillage après inactivité ;
- le mode économie de données, les traductions et la structure responsive ;
- les écrans de connexion, première connexion, inscription, profils, groupes, fil, messagerie et administration.

Le verrouillage par PIN est une protection d'interface locale, pas un mécanisme d'authentification ou de chiffrement. L'authentification réelle doit rester Supabase Auth.

## Backend historique : domaines à migrer

Le backend historique expose des actions pour :
1. Authentification, vérification e-mail, inscription sur invitation, acceptation d'invitation, changement/réinitialisation de mot de passe et sessions.
2. Profils, avatars, recherche de membres, blocage, préférences et export/suppression de compte.
3. Groupes, adhésions, demandes d'accès, invitations, publications, pièces jointes, réactions, signalements et modération.
4. Conversations, messages privés, messages administratifs, notifications, appels et réunions.
5. Annonces, sondages, enquêtes, événements, opportunités, heures de bénévolat, badges, classements et certificats.
6. Ressources, paramètres du site, statistiques d'impact, audit, sauvegardes et fonctions d'administration.

## Actions déjà présentes dans la route RPC Supabase

La route `app/api/rpc/route.ts` autorise actuellement ces 41 actions (présence de route ≠ validation fonctionnelle complète) :

`getMyProfile`, `updateProfile`, `getPublicGroups`, `requestGroupAccess`, `joinGroup`, `leaveGroup`, `getGroupFeed`, `createGroupPost`, `toggleReaction`, `createGroup`, `reviewGroupAccessRequest`, `getDirectory`, `getConversations`, `startConversation`, `getDirectMessages`, `sendDirectMessage`, `sendAdminMessage`, `getMyAdminMessages`, `replyAdminMessage`, `getNotifications`, `markNotificationsRead`, `unreadCount`, `createMeeting`, `getMeetings`, `endMeeting`, `startCall`, `respondCall`, `pollNews`, `createPoll`, `getPolls`, `votePoll`, `closePoll`, `createOpportunity`, `getOpportunities`, `closeOpportunity`, `reviewOpportunity`, `createEvent`, `getEvents`, `rsvpEvent`, `cancelEvent`, `getEventAttendees`.

Les actions d'authentification historique, d'invitation, d'avatars et de pièces jointes ne doivent pas être simulées ni réactivées en réutilisant les anciens jetons ou hashes de mots de passe. Elles doivent être réimplémentées avec Supabase Auth, Storage, RLS et des opérations serveur autorisées.

## Ordre de migration requis

1. Intégrer le HTML/CSS historique dans Next.js et charger le pont RPC ci-dessus, sans casser les images base64, les bannières ni les scripts d'interface.
2. Remplacer le parcours d'authentification historique par Supabase Auth : accès par invitation, vérification e-mail, inscription, récupération de compte et sessions.
3. Migrer chaque action RPC manquante en conservant ses paramètres, retours et règles métier, puis comparer avec le code Apps Script source.
4. Migrer les fichiers et avatars de Drive vers Supabase Storage avec politiques d'accès.
5. Exécuter des tests de parité par rôle (membre, responsable de groupe, administrateur), puis importer les données après validation du mapping.
6. Effectuer une recette visuelle mobile/desktop et une validation de sécurité avant toute bascule de production.

## Sécurité et bascule

- Ne jamais migrer les anciens hashes de mots de passe, clés de session ou challenges.
- Ne jamais considérer le jeton `TOKEN` du navigateur comme preuve d'identité.
- Toutes les opérations métier doivent vérifier la session Supabase et les politiques RLS.
- Garder la production actuelle inchangée jusqu'à ce que la nouvelle application ait passé les tests de parité et d'import.
- Aucune fonctionnalité non migrée ne doit afficher une fausse confirmation de succès.
