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

Les dépendances sont limitées à ces quatre bibliothèques. La base et le modèle
métier seront ajoutés ultérieurement, avec des tests unitaires pour toute logique
métier.
