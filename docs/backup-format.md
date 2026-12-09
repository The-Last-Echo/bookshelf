# Format de sauvegarde Bookshelf

Cette spécification décrit la version 2 des fichiers JSON produits par
Bookshelf. Une sauvegarde contient toutes les données de bibliothèque, sans
chiffrement. Ne partagez pas un fichier si son contenu est confidentiel.

## Structure

La racine est un objet JSON avec les propriétés suivantes :

| Propriété | Type | Description |
| --- | --- | --- |
| `format` | texte | Toujours `bookshelf-backup`. |
| `format_version` | entier | Version du format, actuellement `2`. |
| `app_version` | texte | Version de l'application ayant produit le fichier. |
| `database_schema_version` | entier | Version du schéma Drift à l'export. |
| `exported_at` | texte | Instant d'export en ISO-8601 UTC, terminé par `Z`. |
| `tables` | tableau | Une entrée par table, dans l'ordre défini ci-dessous. |

Chaque entrée de `tables` contient un `name` (nom SQL de la table) et un
tableau `rows`. Chaque ligne est un objet dont les propriétés utilisent les
noms exacts des colonnes SQL. Toutes les tables et colonnes du schéma sont
présentes dans un export. Les lignes supprimées en douceur (`deleted_at` non
`null`) sont incluses.

Les valeurs sont des textes, entiers, booléens JSON (`true`/`false`) ou `null`.
Les identifiants sont des textes. Les dates calendaires et les instants sont
des textes ISO-8601 UTC terminés par `Z`. Une date calendaire est conservée à
minuit UTC ; les horodatages d'audit représentent des instants UTC.
`copies.ownership` accepte `owned` ou `borrowed` ; `loans.direction` accepte
`lent` ou `borrowed` ; `readings.status` accepte `in_progress`, `finished` ou
`abandoned` ; `readings.finished_precision` accepte `day`, `month` ou `year`.
La note d'une lecture (`rating_half_stars`) est un entier de 1 à 10.

Les lignes de chaque table sont triées par `(created_at, id)`. Le document est
indenté de deux espaces. À temps d'export égal, ces règles rendent le document
déterministe.

## Tables de la version 1

Les tables sont écrites dans l'ordre suivant. La liste des colonnes ci-dessous
est exhaustive et suit l'ordre d'écriture dans chaque ligne.

| Table | Colonnes |
| --- | --- |
| `authors` | `id`, `created_at`, `updated_at`, `deleted_at`, `name` |
| `genres` | `id`, `created_at`, `updated_at`, `deleted_at`, `name` |
| `works` | `id`, `created_at`, `updated_at`, `deleted_at`, `title`, `summary`, `is_favorite` |
| `collections` | `id`, `created_at`, `updated_at`, `deleted_at`, `name` |
| `editions` | `id`, `created_at`, `updated_at`, `deleted_at`, `work_id`, `isbn`, `publisher`, `page_count`, `language`, `cover_path`, `format` |
| `copies` | `id`, `created_at`, `updated_at`, `deleted_at`, `edition_id`, `ownership`, `purchase_date`, `purchase_price_cents`, `currency`, `purchase_place`, `condition` |
| `readings` | `id`, `created_at`, `updated_at`, `deleted_at`, `work_id`, `copy_id`, `started_at`, `finished_at`, `finished_precision`, `status`, `rating_half_stars` |
| `reading_progress` | `id`, `created_at`, `updated_at`, `deleted_at`, `reading_id`, `recorded_at`, `current_page` |
| `loans` | `id`, `created_at`, `updated_at`, `deleted_at`, `copy_id`, `direction`, `person_name`, `start_date`, `due_date`, `returned_date` |
| `quotes` | `id`, `created_at`, `updated_at`, `deleted_at`, `work_id`, `text`, `page` |
| `notes` | `id`, `created_at`, `updated_at`, `deleted_at`, `work_id`, `text` |
| `work_authors` | `id`, `created_at`, `updated_at`, `deleted_at`, `work_id`, `author_id` |
| `work_genres` | `id`, `created_at`, `updated_at`, `deleted_at`, `work_id`, `genre_id` |
| `collection_works` | `id`, `created_at`, `updated_at`, `deleted_at`, `collection_id`, `work_id` |

## Évolution de la version 2

La version 2 ajoute `app_settings` avec les colonnes `id`, `created_at`,
`updated_at`, `deleted_at`, `key` et `value`. L'export inclut toutes les
entrées de réglages. L'import d'une version 1 traite cette table comme vide.
Après toute restauration, `online_lookup_enabled` est forcé à `false` dans la
même transaction ; les autres réglages sont restaurés tels quels.

### Historique des versions

| Version | Changement |
| --- | --- |
| 1 | Export et restauration de toutes les tables de bibliothèque. |
| 2 | Ajout des réglages de l'application et désactivation de la recherche en ligne après restauration. |

## Import et compatibilité

L'application valide la sauvegarde entière avant toute écriture. Elle refuse
les formats invalides, les tables absentes, les champs obligatoires absents,
les valeurs de type incorrect, les dates qui ne sont pas UTC, les identifiants
dupliqués, les valeurs d'énumération inconnues, les relations non résolues et
les incohérences des lectures. `finished_at` et `finished_precision` doivent
être tous deux renseignés ou tous deux absents ; une lecture `in_progress`
exige `started_at`, et celui-ci ne peut pas dépasser la fin de la période
indiquée par `finished_at` et sa précision. La taille maximale est de 50 Mio.

Les tables et champs inconnus sont ignorés et signalés dans les avertissements
d'inspection. Une table attendue manquante ou un champ obligatoire absent est
une erreur. L'import remplace toute la bibliothèque dans une transaction :
une erreur restaure l'état antérieur. Les identifiants et horodatages sont
conservés. Les relations restent actives après l'import.

Une évolution incompatible du contenu doit incrémenter `format_version`.
Une sauvegarde dont la version de format est plus récente que celle prise en
charge est refusée.
