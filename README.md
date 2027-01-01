# Bookshelf

[![CI](https://github.com/The-Last-Echo/bookshelf/actions/workflows/ci.yml/badge.svg)](https://github.com/The-Last-Echo/bookshelf/actions/workflows/ci.yml)

Bookshelf est une application Android pour cataloguer une bibliothèque personnelle de livres papier.
Elle fonctionne hors ligne et conserve les données localement, sans compte.

**Statut :** pré-version disponible, voir [les releases](https://github.com/The-Last-Echo/bookshelf/releases).

## Principes

Hors ligne · Sans compte · Sans publicité · Sans collecte de données · GPL-3.0

## Fonctionnalités

- Bibliothèque locale et recherche.
- Ajout manuel avec validation d'ISBN et recherche de livres en ligne.
- Fiche d'un livre, modification et suppression annulable.
- Gestion de plusieurs exemplaires et éditions par livre.
- Suivi de lecture, prêts et emprunts, collections et favoris.
- Statistiques locales sur les lectures, notes, pages, genres et prêts.
- Filtres de bibliothèque et sauvegarde, vérification et restauration.
- Scan du code-barres d'un livre par la caméra, lu localement sur le téléphone.
- Pas encore disponibles : couvertures et rappels de prêt.

## Installation (Android 7.0 ou plus récent)

La version actuelle est une pré-version, à installer à la main :

1. Téléchargez `bookshelf-X.Y.Z.apk` et son fichier `.sha256` depuis la
   [dernière release](https://github.com/The-Last-Echo/bookshelf/releases).
2. Facultatif : vérifiez le fichier avec `sha256sum -c bookshelf-X.Y.Z.apk.sha256`.
3. Ouvrez l'APK sur le téléphone et autorisez l'installation depuis votre
   navigateur ou votre gestionnaire de fichiers. Android ou Play Protect peut
   signaler que l'application est inconnue : elle n'est pas distribuée par le
   Play Store.

Exportez une sauvegarde avant de mettre à jour ou de changer de téléphone :
les données ne quittent jamais l'appareil.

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

## Sources de données et licences

La recherche de métadonnées peut interroger explicitement la [BnF](https://catalogue.bnf.fr/)
(attribution : Bibliothèque nationale de France, données sous [Licence Ouverte](https://www.etalab.gouv.fr/licence-ouverte-open-licence/))
et [Open Library](https://openlibrary.org/). Les notices sont attribuées à leur
source ; les conditions varient selon les données cataloguées et les images.
Les couvertures Open Library sont servies par son API dédiée ; les couvertures
BnF ne sont pas utilisées tant que leurs conditions de réutilisation ne sont
pas établies.
