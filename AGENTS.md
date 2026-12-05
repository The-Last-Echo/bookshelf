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

## Dépendances autorisées

- `drift` : accès typé à la base SQLite et définition des requêtes.
- `drift_flutter` : intégration de Drift et de SQLite dans l'application Flutter.
- `flutter_riverpod` : gestion de l'état et injection des dépendances.
- `go_router` : déclaration des routes et navigation dans l'application.
- `material_ui` : composants Material de l'interface Flutter.
