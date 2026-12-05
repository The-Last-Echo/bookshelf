# ADR 0001 : choix de la pile technique

- **Statut :** accepté
- **Date :** 2026-12-05

## Contexte

Bookshelf est une bibliothèque personnelle de livres papier, offline-first et
Android d'abord. Le projet ne requiert ni compte, ni publicité, ni service Google.

## Décisions

- **Flutter** pour construire l'application Android avec une interface déclarative
  et un seul code source.
- **Drift** et **drift_flutter** pour une base SQLite locale typée, adaptée au
  fonctionnement hors ligne et aux migrations explicites.
- **Riverpod** (`flutter_riverpod`) pour gérer l'état et injecter les dépendances
  sans lier l'interface aux accès aux données.
- **go_router** pour déclarer la navigation et conserver l'état des onglets de
  premier niveau.

## Conséquences

Les dépendances applicatives restent limitées aux bibliothèques autorisées dans
`AGENTS.md`. `drift_dev` et `build_runner` sont des outils de développement pour
générer le code et exporter les schémas ; `uuid` génère les identifiants de la
base. Le modèle de données est documenté dans
[`0003-modele-de-donnees.md`](0003-modele-de-donnees.md).
