# ADR 0008 : mise à jour des dépendances

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte et décision

Avec Flutter 3.50.1 / Dart 3.14.0, `build_runner` signalait que la version du
SDK dépassait la version de langage de l'analyzer (3.14.0 contre 3.12.0).
`flutter pub upgrade` sous les contraintes d'origine ne changeait qu'un paquet
transitif (`vector_math`) et l'avertissement persistait. `drift_dev 2.31.0`
bornait `analyzer` à `<11.0.0` et `build_runner 2.15.1` à `<14.0.0`.

Les contraintes directes ont été relevées au minimum compatible :

| Paquet | Avant (verrouillé) | Après (verrouillé) | Contrainte retenue |
| --- | --- | --- | --- |
| `drift` | 2.31.0 | 2.34.4 | `>=2.32.0 <2.35.0` |
| `drift_flutter` | 0.2.8 | 0.3.1 | `^0.3.1` |
| `drift_dev` | 2.31.0 | 2.34.6 | `>=2.34.6 <2.35.0` |
| `build_runner` | 2.15.1 | 2.16.2 | `>=2.16.2 <2.17.0` |

`drift_dev 2.34.6` et `build_runner 2.16.2` acceptent analyzer 14.x; la
résolution verrouille `analyzer 14.7.0`. `drift` 2.32.0 est le premier de la
branche nécessaire pour SQLite 3 et `drift_flutter 0.3.x`; drift 2.34.4 est
la version compatible résolue avec drift_dev 2.34.6. Les publications retenues
datent respectivement du 2 septembre, 11 juillet, 2 septembre et 7 octobre 2026,
donc elles dépassent toutes le délai de 14 jours.

La mise à jour majeure transitive de `sqlite3` (2.9.4 → 3.9.1) suit le guide
[UPGRADING_TO_V3](https://github.com/simolus3/sqlite3.dart/blob/main/UPGRADING_TO_V3.md).
Le projet n'importe pas directement `sqlite3_flutter_libs` ni
`sqlcipher_flutter_libs` et ne personnalise pas le chargement natif. La version
3.9.2 de sqlite3, publiée le 22 novembre 2026 (13 jours avant cette mise à jour),
n'a pas été retenue ; le verrou conserve la précédente, 3.9.1, publiée le
8 novembre. Les versions 0.6.0+eol et 0.7.0+eol de ces deux paquets Flutter
restent transitives via drift_flutter 0.3.1 ; leurs publications indiquent
qu'elles ne font plus rien et ne remplacent pas les hooks natifs de sqlite3.

Les changements de version majeure transitive sont :

- `analyzer` 10.2.0 → 14.7.0 et `_fe_analyzer_shared` 96.0.0 → 111.0.0 :
  BSD-3-Clause, publiés par l'équipe Dart (`tools.dart.dev`) et activement
  maintenus dans le dépôt du SDK Dart (versions publiées le 29 octobre 2026).
- `sqlite3` 2.9.4 → 3.9.1 : MIT, éditeur vérifié `simonbinder.eu`, dépôt actif
  et publication de la version retenue le 8 novembre 2026.

Les licences BSD-3-Clause et MIT sont compatibles avec GPL-3. Le verrou conserve
également `package_config` 2.2.0 plutôt que de faire une montée majeure
facultative vers 3.0.0. Aucun changement de version n'a été fait au SDK Flutter,
à `environment`, au schéma ou au `CHANGELOG.md`.

## Versions laissées en retard lors de la décision du 06/12/2026

- `go_router` 17.5.0 était alors conservé à la place de 18.1.5 : cette montée
  majeure était interdite par la phase C.
- `build_runner` restait alors sur 2.16.2 plutôt que 2.17.1 : cette dernière
  exigeait `build` 5.x. La borne `<2.17.0` évitait cette montée majeure alors
  jugée non nécessaire ; 2.16.2 suffisait pour analyzer 14.x.
- `drift_dev` était conservé à 2.34.6 plutôt qu'à 2.35.3. La version 2.35.2
  change la génération des noms de colonnes SQL tels que `text`, ce qui aurait
  rendu inapplicable l'ajustement manuel documenté dans l'ADR 0005 si les
  snapshots de migration avaient dû être régénérés. drift et drift_dev étaient
  donc bornés à `<2.35.0` en attendant de réviser cette procédure.
- `drift` était conservé à 2.34.4 plutôt qu'à 2.35.4, pour rester dans la
  branche compatible avec les bornes alors retenues et éviter une montée sans
  nécessité pour corriger l'avertissement.

## Adoption du 31/12/2026

Versions adoptées :

| Paquet | Version |
| --- | --- |
| `drift` | 2.36.0 |
| `drift_dev` | 2.36.0 |
| `build_runner` | 2.17.2 |
| `uuid` | 4.7.0 |
| `go_router` | 18.2.1 |
| `material_ui` | 1.14.0 |
| `file_picker` | 13.6.3 |
| `path_provider` | 2.1.7 |
| `xml` | 7.2.0 |

`drift_flutter` 0.3.1, `flutter_riverpod` 3.5.0 et `flutter_lints` 6.0.0
restent inchangés. Le plafond de `drift` et `drift_dev` est relevé à `<2.37.0`
(contraintes `>=2.36.0 <2.37.0`) : le schéma SQL est identique, les snapshots
de migration sont inchangés et les tests passent.

Rappel de la règle des 14 jours : au 31/12/2026, toute version directe ou
transitive retenue doit avoir été publiée le 17/12/2026 ou avant. Les dates de
publication de chaque version modifiée dans `pubspec.lock` ont été vérifiées
sur l'API de pub.dev.

`TableMigration` n'est plus expérimental depuis drift 2.32.0. Les trois
directives `ignore: experimental_member_use` de
`lib/data/database/app_database.dart` ont été laissées intactes ; aucune
directive n'a été retirée.

## Mise à jour future

Avec Flutter 3.50.1, commencer par `flutter pub outdated` et conserver sa sortie.
Avant chaque adoption, vérifier sur pub.dev la date de publication ; si elle
est inférieure à 14 jours, choisir la version précédente. Lire les changelogs
et guides de migration des paquets directs concernés, puis relever uniquement
les bornes nécessaires. Pour une évolution de drift_dev, vérifier d'abord que
les ajustements manuels de l'ADR 0005 s'appliquent toujours ; si ce n'est pas
le cas, arrêter avant de régénérer les snapshots.

Après résolution, exécuter deux fois `dart run build_runner build` et vérifier
que la seconde exécution ne change aucun fichier généré, puis lancer
`flutter analyze` et `flutter test`. Vérifier enfin que `git diff drift_schemas`
est vide en l'absence de changement de schéma. Toute évolution réelle du schéma
doit suivre les migrations et exports décrits dans l'ADR 0005.

## Épingles du scan ISBN du 31/12/2026

La résolution de `flutter_zxing 4.2.0` a produit plusieurs versions publiées
après le plafond du 17/12/2026. Elles ont été remplacées par les dernières
versions stables publiées à cette date ou avant :

| Paquet | Refusé | Épinglé | Retrait possible |
| --- | --- | --- | --- |
| `archive` | 4.8.3, 26/12/2026 | 4.7.1 | 09/01/2027 |
| `camera_android_camerax` | 0.7.6+5, 23/12/2026 | 0.7.6+4 | 06/01/2027 |
| `camera_avfoundation` | 0.11.1+1, 30/12/2026 | 0.11.1 | 13/01/2027 |
| `image` | 4.15.1, 26/12/2026 | 4.13.1 | 09/01/2027 |
| `image_picker_android` | 0.8.13+26, 23/12/2026 | 0.8.13+25 | 06/01/2027 |

Le verrou final ne contient aucune version de paquet hébergé publiée après
le 17/12/2026. Les épingles peuvent être retirées à la date indiquée, après
une nouvelle vérification du verrou et une résolution compatible.
