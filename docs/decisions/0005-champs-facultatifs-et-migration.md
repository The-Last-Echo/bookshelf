# ADR 0005 : champs facultatifs et migration v2

- **Statut :** accepté
- **Date :** 2026-12-05

## Contexte

Des champs bibliographiques et d'acquisition facultatifs étaient enregistrés
avec `''` ou `0`. Ces valeurs fictives empêchent de distinguer une information
absente d'une valeur réelle et faussent les statistiques.

## Décisions

- Les colonnes `editions.publisher`, `page_count`, `language` et `cover_path`,
  `copies.purchase_date`, `purchase_price_cents`, `purchase_place` et
  `condition`, ainsi que `works.summary`, acceptent `NULL`.
- La migration v1 vers v2 recrée les tables `works`, `editions` et `copies`
  selon le mécanisme Drift `TableMigration`, préserve leurs lignes et leurs
  clés étrangères et convertit les chaînes vides en `NULL` ainsi que
  `editions.page_count = 0` en `NULL`.
- `TableMigration` déclenche le diagnostic Drift `experimental_member_use`.
  Les trois usages sont masqués localement, avec l'accord du propriétaire :
  c'est l'outil prévu par Drift pour recréer une table et la migration est
  couverte par un test de migration avec des lignes v1 réelles.
- La sortie actuelle de `drift_dev schema generate` produit des membres
  `text` incompatibles avec `Table.text()` pour les colonnes SQL `text` de
  `quotes` et `notes`, ainsi que des types génériques incomplets.
- Le domaine représente les informations facultatives par des valeurs
  nullables. Le dépôt supprime les espaces autour du texte et transforme un
  texte vide en `NULL`; il ne convertit pas une valeur numérique explicitement
  fournie, sauf `page_count = 0`, valeur historique utilisée comme absence.
- Le formulaire d'ajout n'invente pas de date d'achat, de prix, de condition,
  d'éditeur, de langue, de couverture ou de résumé.

## Colonnes NOT NULL maintenues

`editions.format` et `copies.currency` restent NOT NULL avec leurs valeurs par
défaut (`paper` et `EUR`). Les autres colonnes NOT NULL représentent des
identifiants, des relations ou des données requises par leur entité, telles
que le titre, le nom, le statut ou la date de début d'une lecture.

## Vérification de migration

Avec `drift_schema_v1.json` et `drift_schema_v2.json` à jour, régénérer les
fichiers du vérificateur avec :

```sh
dart run drift_dev schema generate drift_schemas/ test/data/database/generated_migrations/
```

La génération actuelle requiert les ajustements manuels suivants, à refaire
après chaque régénération :

- Dans `schema_v1.dart` et `schema_v2.dart`, renommer le getter généré `text`
  de `Quotes` en `quoteText` et celui de `Notes` en `noteText`, puis utiliser
  ces noms dans leurs listes `$columns`. Le nom SQL reste `text`.
- Dans les deux fichiers de version, typer chaque mixin `TableInfo` avec
  `TableInfo<NomDeTable, dynamic>` et utiliser le paramètre super pour les
  constructeurs `DatabaseAtV1` et `DatabaseAtV2`.
- Dans les trois fichiers générés, retirer la directive
  `ignore_for_file: type=lint,unused_import`. Dans `schema.dart`, retirer aussi
  le `const` redondant de la liste `versions`.
