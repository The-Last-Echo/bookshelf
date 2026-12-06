# Bookshelf

[![CI](https://github.com/The-Last-Echo/bookshelf/actions/workflows/ci.yml/badge.svg)](https://github.com/The-Last-Echo/bookshelf/actions/workflows/ci.yml)

Bookshelf est une application Android pour cataloguer une bibliothèque personnelle de livres papier.
Elle fonctionne hors ligne et conserve les données localement, sans compte.

**Statut :** en construction, aucune version publiée.

## Principes

Hors ligne · Sans compte · Sans publicité · Sans collecte de données · GPL-3.0

## Fonctionnalités

- Bibliothèque locale et recherche.
- Ajout manuel avec validation d'ISBN.
- Fiche d'un livre, modification et suppression annulable.
- Gestion de plusieurs exemplaires et éditions par livre.
- Suivi de lecture, prêts et emprunts, collections et favoris.
- Filtres de bibliothèque et sauvegarde, vérification et restauration.
- Pas encore disponibles : scan, recherche en ligne, statistiques et rappels.

## Lancer le projet

Prérequis : Flutter stable **3.50.1** (version testée).

```sh
flutter pub get
dart run build_runner build
flutter run
flutter analyze
flutter test
```

## Structure

- `lib/core/` : éléments communs et fournisseurs.
- `lib/data/` : base de données et dépôts.
- `lib/domain/` : modèle et règles métier.
- `lib/features/` : écrans organisés par fonctionnalité.
- `test/` : tests unitaires et de widgets.

Consignes du dépôt : [AGENTS.md](AGENTS.md) · [Décisions d'architecture](docs/decisions/)

## Licence

[GNU General Public License v3.0](LICENSE).
