# ADR 0018 : interface de sauvegarde

- **Statut :** accepté
- **Date :** 2026-12-06

## Décisions

- La page « Sauvegarde » utilise `BackupService` via Riverpod et une passerelle
  de fichiers abstraite. Les fichiers de sécurité sont conservés dans le
  dossier privé de l'application et limités aux trois plus récents.
- Avant tout remplacement, l'application valide le fichier, demande une
  confirmation explicite et crée une sauvegarde de sécurité. Si cette
  sauvegarde échoue, la restauration est abandonnée. Le partage de fichiers
  n'est pas inclus.
- Les fichiers exportés ne sont pas chiffrés. Il n'y a pas de sauvegarde
  automatique ni de fusion des bibliothèques.

## Vérifications des dépendances

### A.1 — Version stable de `file_picker`

Le [registre pub.dev](https://pub.dev/packages/file_picker/versions) indiquait
`13.5.0` comme dernière version stable, publiée le 6 décembre 2026 à
13:45:27 UTC. Cette version, publiée moins de 14 jours auparavant, n'a pas été
retenue. `13.4.1`, publiée le 21 novembre 2026 à 16:31:27 UTC, a été choisie et
épinglée dans `pubspec.yaml`. `path_provider` est résolu en `2.1.6`, publié le
15 juin 2026.

### A.2 — Licences des paquets résolus

Le fichier `LICENSE` de chaque paquet ajouté au lockfile pour cette
fonctionnalité a été lu. Les licences MIT et BSD-3-Clause sont compatibles avec
la licence GPL-3.0 du projet. `dbus` est sous MPL-2.0 ; le texte de sa licence
autorise les licences secondaires GPL version 2.0 ou ultérieure, et le fichier
ne porte pas d'avis d'incompatibilité avec ces licences. Aucun fichier LICENSE
manquant ni licence inconnue ou incompatible n'a été relevé.

| Licence | Paquets et versions résolus |
| --- | --- |
| MIT | `android_file_picker` 2.3.0, `file_picker` 13.4.1, `file_picker_darwin` 2.6.0, `file_picker_linux` 2.0.6, `file_picker_platform_interface` 4.4.0, `file_picker_web` 4.2.3, `petitparser` 7.3.0, `windows_file_picker` 2.1.0, `xml` 7.2.0 |
| BSD-3-Clause | `cross_file` 0.3.5+5, `ffi_leak_tracker` 0.1.2, `win32` 6.4.0 |
| MPL-2.0 | `dbus` 0.8.1 |

`path_provider` et ses implémentations déjà présentes dans le lockfile
(`path_provider_android` 2.3.1, `path_provider_foundation` 2.6.0,
`path_provider_linux` 2.2.2, `path_provider_platform_interface` 2.1.3 et
`path_provider_windows` 2.3.0) ont également été vérifiés dans leurs fichiers
LICENSE ; ils sont sous BSD-3-Clause.

### A.3 — Version du plugin Android

Le lockfile résout `android_file_picker` en `2.3.0`, supérieur au minimum
requis `2.1.6`. Aucune contrainte supplémentaire n'est nécessaire.

### A.4 — Dépendances Android et manifeste fusionné

L'arbre Gradle `debugRuntimeClasspath` ne contient ni `com.google.android.gms`
ni Firebase. Le manifeste fourni par `android_file_picker` ajoute uniquement
des requêtes de visibilité pour les actions Android de sélection et
d'enregistrement de documents ; il ne déclare pas de permission.

Le manifeste fusionné debug contient les permissions suivantes :

- `android.permission.INTERNET`, provenant du manifeste debug du projet ;
- `io.github.thelastecho.bookshelf.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`,
  une permission de signature déclarée et demandée par AndroidX Core 1.18.0.

La seconde est générée par AndroidX Core, pas par `file_picker`. Aucun accès
au stockage ni aucune permission runtime n'est ajouté par le plugin. Le build
APK Android debug a réussi dans cet environnement.

La résolution Gradle a aussi émis des avertissements de dépréciation AGP 9
concernant `android.builtInKotlin=false`, `android.newDsl=false`, les API
`applicationVariants`/`testVariants`/`unitTestVariants`/`libraryVariants` et le
plugin Kotlin Android, pour le projet et certains plugins. Ils n'ont pas été
supprimés ni masqués dans le cadre de cette tâche.

### A.5 — Maintenance

- [`vicajilau/flutter_file_picker`](https://github.com/vicajilau/flutter_file_picker)
  est le dépôt du plugin ; le compte `vicajilau` en est le mainteneur public.
  Le dernier commit du dépôt vérifié est
  [`f4f0156`](https://github.com/vicajilau/flutter_file_picker/commit/f4f015635b274275d3cb9ed201a3906cad1d6a23),
  daté du 6 décembre 2026. Le paquet est publié par le compte pub.dev vérifié
  `victorcarreras.dev`.
- [`flutter/packages`](https://github.com/flutter/packages), dépôt de
  `path_provider`, est maintenu par l'équipe Flutter et publié par
  `flutter.dev`. Le dernier commit vérifié touchant le paquet est
  [`4765bd9`](https://github.com/flutter/packages/commit/4765bd950d31784578608cfbb0c723453cc49216),
  daté du 11 novembre 2026. Le dépôt a continué à recevoir des commits depuis.

## Limites

Les sauvegardes sont locales et non chiffrées ; leur partage n'est pas
implémenté. Il n'existe ni sauvegarde automatique ni fusion. La restauration
remplace la bibliothèque entière après validation et confirmation.

## Diagnostic de l'export

Le défaut est localisé dans la description des colonnes de
`BackupService`. `reading_progress.recorded_at` est déclaré `DateTimeColumn`
dans Drift et représente l'instant où la progression est enregistrée. Il était
pourtant typé `date` dans la table de sauvegarde. L'export encodait une valeur
SQLite entière en ISO-8601 UTC, puis `inspect` la refusait parce qu'une
`date` doit être à minuit. Les horodatages `created_at`/`updated_at` sont aussi
des entiers SQLite en secondes et sont traités comme des instants. La cause
n'est donc ni le type SQLite, ni l'unité, ni le fuseau local, ni une précision
sub-seconde : c'est la mauvaise classification instant/date calendaire.

Le type de stockage des colonnes est maintenant pris dans les définitions
Drift. La liste explicite des dates calendaires reste limitée aux colonnes
choisies par l'utilisateur (`purchase_date`, dates de lecture et dates de
prêt) ; les autres `DateTimeColumn` exportent des instants. Le test
`exports progress recorded by the real repository with the local clock` crée
une base fichier, écrit la progression via `recordProgress`, observe
`typeof(recorded_at)`, la valeur brute et `created_at`, puis vérifie que
l'export s'inspecte. Le test `exports every Drift date column as an ISO-8601
UTC string` couvre les colonnes déclarées `dateTime` dans toutes les tables.
Les bases v1, v2 et v3 sont aussi alimentées avant migration, puis exportées,
inspectées et comparées table par table après restauration par les tests de
migration.

### Hypothèses et preuves

| Hypothèse | État | Preuve / limite |
| --- | --- | --- |
| La colonne n'était pas reconnue comme date par l'exporteur. | Réfutée | `recorded_at` est une `DateTimeColumn` Drift ; son type de sauvegarde manuel était néanmoins `date`. |
| Unité SQLite différente (secondes, millisecondes ou texte). | Réfutée par le chemin d'écriture | Drift stocke les `DateTimeColumn` SQLite en secondes ; le test ajouté interroge `typeof()` et compare la valeur brute à `created_at`. Exécution non disponible dans cet environnement. |
| L'horloge locale provoque le rejet. | Réfutée par la cause du validateur | Le dépôt convertit l'horloge en UTC avant stockage ; la validation rejetait un instant non-minuit parce qu'il était étiqueté `date`. |
| Une précision différente explique le rejet. | Réfutée par la cause du validateur | L'encodeur produit une ISO-8601 depuis les secondes SQLite ; le type `instant` accepte l'heure. La production sur téléphone n'a pas été instrumentée ici. |
| Le fournisseur Android de documents échoue pendant l'enregistrement. | Non démontrée | La panne signalée apparaît lors de `inspect` sur le JSON généré, avant l'appel à `saveFile`. Les sources des plugins n'étaient pas disponibles dans le cache local de cette session ; leur contrat Android n'a pas pu être revalidé ici. |

La passerelle transmet `fileName`, `bytes`, `mimeType` et traite le résultat
nul comme une annulation ; elle encapsule les exceptions en conservant leur
objet cause et leur pile. La confirmation du contrat exact dans les sources
résolues de `file_picker` 13.4.1 et `android_file_picker` 2.3.0 reste à faire :
les chemins de cache `~/.pub-cache/hosted/pub.dev/file_picker-13.4.1/` et
`~/.pub-cache/hosted/pub.dev/android_file_picker-2.3.0/` n'existaient pas sur
ce poste. Le binaire Flutter spécifié (`/home/nohan/develop/flutter/bin/flutter`)
était également absent, et aucun autre binaire `flutter`/`dart` n'a été trouvé.
Les nouveaux tests, `flutter analyze` et `flutter test --reporter expanded`
n'ont donc pas été exécutés dans cette session ; aucun résultat n'est présumé.
