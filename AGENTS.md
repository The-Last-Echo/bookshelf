# Règles du projet

- Organiser le code par fonctionnalités dans `lib/core`, `lib/data`,
  `lib/domain` et `lib/features/<nom>`.
- L'interface n'accède jamais directement à la base de données.
- Ne pas ajouter de dépendance sans justification écrite.
- Toute logique métier doit avoir des tests unitaires.
- Ne jamais affirmer qu'un test passe sans l'avoir exécuté.
- Ne jamais modifier de fichier hors du périmètre demandé.
- Ne jamais masquer un avertissement ou une erreur du linter (ignore, exclusion)
  sans accord explicite du propriétaire du projet ; signaler le problème à la
  place.
- Ne jamais commiter ni pousser sans demande explicite.
- Ne jamais ajouter de ligne `Co-authored-by` ni de mention d'outil dans les
  messages de commit.
- `lib/domain` n'importe ni Flutter ni Drift.
- Toute modification du schéma exige une migration Drift et un nouvel export
  dans `drift_schemas/`.
- Les fichiers de `test/data/database/generated_migrations/` sont générés ;
  toute modification à la main doit être documentée dans l'ADR de la migration.

## Dépendances autorisées

- `drift` : accès typé à la base SQLite et définition des requêtes.
- `drift_flutter` : intégration de Drift et de SQLite dans l'application Flutter.
- `drift_dev` : génération du code Drift et export des schémas de base de données.
- `build_runner` : exécution des générateurs de code Dart, notamment Drift.
- `uuid` : génération des identifiants UUID v4 des lignes de la base.
- `flutter_riverpod` : gestion de l'état et injection des dépendances.
- `go_router` : déclaration des routes et navigation dans l'application.
- `material_ui` : composants Material de l'interface Flutter.
