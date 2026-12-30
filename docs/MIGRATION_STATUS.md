# Global Bipoca Alliances — état de migration

## Pourquoi cette branche existe
La branche `migration-foundation-20261230` contient le socle Next.js / Supabase. Elle n'est pas fusionnée dans `main` afin de ne pas déclencher un déploiement de production ni remplacer l'interface actuelle.

## Ce qui est ajouté
- Next.js App Router + TypeScript.
- Client Supabase côté serveur avec cookies via `@supabase/ssr`.
- `GET /api/health` pour contrôler la configuration.
- `POST /api/rpc` avec validation stricte, vérification de session Supabase et réponse explicite `501 RPC_NOT_MIGRATED` pour les actions métier non encore implémentées.
- Exemple d'environnement sans clé secrète.
- Le pont frontend existant reste en mode Apps Script par défaut.

## Ce qui n'est PAS terminé
L'inventaire historique comporte 121 actions enregistrées, une action supplémentaire et 138 appels RPC frontend littéraux. Aucune de ces actions métier n'est déclarée migrée dans cette fondation. Il faut traduire la logique métier du backend Apps Script, les règles d'accès, les formats de retour et les effets secondaires, puis tester chaque action.

## Règles de sécurité
- Le paramètre historique `TOKEN` n'est pas une preuve d'identité.
- Aucune clé `service_role` dans le navigateur ni dans Git.
- Ne pas importer les anciens hashes de mots de passe, sessions ou challenges dans Supabase Auth.
- Ne pas rendre accessibles directement les tables de staging JSONB.
- Les actions d'administration doivent vérifier le rôle côté serveur, pas seulement l'existence d'une session.
- Garder le dépôt privé : le SQL d'import peut contenir des données personnelles.

## Mise en route
1. Créer les variables Vercel à partir de `.env.example`.
2. Installer les dépendances avec `npm install` et générer/committer `package-lock.json`.
3. Vérifier `/api/health`.
4. Migrer les domaines par lots avec schéma normalisé, RLS et tests de parité.
5. N'activer `window.GB_RPC_MODE = "supabase"` qu'après validation complète du lot correspondant et seulement quand le pont sait router les actions migrées et non migrées sans perte de fonctionnalité.

Ne pas fusionner dans `main` ni promouvoir sur Vercel avant validation de l'interface et du plan de retour arrière.
