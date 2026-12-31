# Import historique du classeur BIPOCA

Le classeur `SOCIALMEDIA BIPOCA AI SOCIAL DATA BASE.xlsx` est la source historique de référence pour les feuilles structurées. Le script `migration/import_legacy_workbook.py` archive chaque feuille non vide dans sa table `public.*` de staging, sous `legacy_payload`, avec l'identifiant original dans `legacy_id`.

## Précautions

- Import idempotent : réexécuter le script fusionne les lignes sur `legacy_id`.
- Aucune ligne staging n'est supprimée.
- Aucune identité Supabase Auth n'est créée ou modifiée.
- Les sessions et défis historiques sont archivés comme données historiques ; ils ne sont jamais réactivés.
- Les empreintes de mots de passe restent dans le staging privé et ne sont jamais affichées.
- Les photos encodées dans `Users.avatar_data` sont conservées dans le JSON historique. Le script ne les publie pas et ne les expose pas.
- Les références Drive des pièces jointes restent conservées ; les octets des fichiers doivent encore être récupérés séparément.
- Les lignes ne sont pas copiées dans `core_*` automatiquement : cela nécessite une résolution sûre des identités et des relations FK.

## Exécution contrôlée

Utiliser un environnement Python avec `openpyxl` installé. Télécharger le classeur original depuis la bibliothèque de fichiers, puis définir localement :

```bash
export SUPABASE_URL="https://snqrxllemmnbypkilsbl.supabase.co"
export SUPABASE_SERVICE_ROLE_KEY="<clé service-role depuis le gestionnaire de secrets>"
python migration/import_legacy_workbook.py "/chemin/SOCIALMEDIA BIPOCA AI SOCIAL DATA BASE.xlsx" --dry-run
python migration/import_legacy_workbook.py "/chemin/SOCIALMEDIA BIPOCA AI SOCIAL DATA BASE.xlsx"
```

Ne jamais mettre la clé service-role dans GitHub, le navigateur ou un fichier commité.

Après import, comparer le nombre de lignes par feuille avec le classeur, contrôler les 10 utilisateurs, 214 groupes, 443 adhésions, 46 publications/messages, 10 conversations, 13 pièces jointes et 549 entrées d'audit. Vérifier les contenus des avatars avant tout transfert Storage.

## Étapes restantes avant activation

1. Exécuter le script depuis un poste ou runner sécurisé disposant du classeur et du secret Supabase.
2. Vérifier les totaux et les empreintes de contenu.
3. Réconcilier les 10 utilisateurs avec les profils Auth, sans attribuer les données à l'administrateur par défaut.
4. Migrer les enregistrements validés vers `core_*` et téléverser les médias dans Storage.
5. Tester l'application en preview, puis seulement après validation décider d'une mise en production et du DNS.
