# ADR 0007 : intégration continue

- **Statut :** accepté
- **Date :** 2026-12-06

## Décisions

- La CI utilise Flutter stable **3.50.1**, une version exacte, pour que chaque
  exécution utilise le même SDK et donne des résultats reproductibles.
- Les actions tierces sont référencées par le SHA complet d'un commit, et non
  par un tag mutable. Les versions correspondantes sont publiées depuis plus
  de 14 jours ; les SHA ont été vérifiés auprès de GitHub.
- Les permissions du workflow se limitent à `contents: read`. Aucun accès
  d'écriture n'est nécessaire pour installer les dépendances, générer le code,
  analyser le projet et exécuter les tests.
- Après `build_runner`, `git diff --exit-code -- lib/` vérifie que le code Dart
  généré suivi dans `lib/` est déjà à jour.
- La CI ne signe pas l'application et ne publie ni artefact ni version. Elle ne
  requiert aucun secret.
- La suite de tests s'exécute sous UTC, America/Los_Angeles et Pacific/Auckland.
  Un serveur configuré en UTC ne détecte pas les erreurs qui confondent le jour
  local de l'utilisateur avec le jour UTC.

## Contrôles de la CI

Le workflow installe les dépendances, génère le code, vérifie les fichiers
générés, puis exécute `flutter analyze` et `flutter test`.
