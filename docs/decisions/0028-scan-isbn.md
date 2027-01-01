# ADR 0028 : scan d'ISBN par caméra

- **Statut :** accepté
- **Date :** 2026-12-31

## Décisions

- `flutter_zxing` est retenu en version exacte 4.2.0. Cette dépendance vérifiée
  chez khoren.dev fournit une lecture locale avec zxing-cpp, sans ML Kit, sans
  service Play et sans envoi d'image. Les licences MIT des paquets principaux
  sont compatibles avec GPL-3.0. CameraX reste un composant AndroidX ; aucune
  dépendance obligatoire aux services Google n'est ajoutée.
- Le scanner lit les formats `BarcodeFormat.ean13`, `BarcodeFormat.ean8`,
  `BarcodeFormat.upcA` et `BarcodeFormat.qrCode` de
  `flutter_zxing 4.2.0`. Seul un EAN-13 validé par le domaine est accepté :
  préfixe 978 ou 979, exactement treize chiffres sans espace ni signe, et clé
  ISBN-13 valide par la fonction existante. Le format détecté est conservé
  jusqu'à cette validation : un QR Code contenant une chaîne ISBN valide n'est
  donc pas accepté. Le filtre `qrCode` de cette version inclut également Micro
  QR et rMQR ; comme les autres formats non EAN-13, ils sont signalés. Tout
  autre code lu est signalé par un SnackBar flottant « Ce code n'est pas un
  ISBN », visible environ deux secondes au-dessus des commandes du bas. Une
  même valeur scannée ne répète pas l'avertissement pendant trois secondes ;
  une autre valeur remplace l'avertissement courant. Le retour haptique utilise
  `HapticFeedback.lightImpact` et ne demande aucune permission. L'écran reste
  ouvert après un code non ISBN.
- Le widget natif est fourni derrière un fournisseur Riverpod remplaçable. Les
  tests utilisent un faux scanner ; ils ne chargent ni bibliothèque native,
  ni caméra, ni réseau.
- Le fournisseur du pilote est `autoDispose` : le pilote et son
  `ScannerController` sont libérés par `ref.onDispose` lorsque l'écran n'en
  dépend plus, puis recréés à sa prochaine ouverture.
- Le formulaire d'ajout et la recherche en ligne utilisent le même fournisseur.
  Le résultat remplit la saisie sans modifier les validations ni la détection
  de doublon. Dans la recherche, le flux existant vérifie d'abord l'accord au
  premier usage avant toute requête.
- Le scan n'enregistre aucune image et n'effectue aucun appel réseau. La saisie
  manuelle reste disponible à tout moment.

## Caméra et Android

Le constructeur natif de flutter_zxing ouvre `CameraController` avec
`enableAudio: false` dans
`~/.pub-cache/hosted/pub.dev/flutter_zxing-4.2.0/lib/src/scanning/camera/camera_source_native.dart`,
ligne 224.

Le manifeste retire `RECORD_AUDIO`, `READ_EXTERNAL_STORAGE` et
`WRITE_EXTERNAL_STORAGE` avec `tools:node="remove"`. Le rapport de fusion
régénéré par `flutter build apk --debug` attribue `RECORD_AUDIO` et
`WRITE_EXTERNAL_STORAGE` à `camera_android_camerax`. Il ne permet pas
d'identifier l'origine de `READ_EXTERNAL_STORAGE` dans la fusion courante.
`INTERNET` reste déclaré dans le manifeste principal pour les sources en ligne,
tandis que `ACCESS_NETWORK_STATE` est ajouté par
`androidx.media3:media3-common:1.9.0`. `CAMERA` est ajoutée par
`camera_android_camerax`.

`android.hardware.camera`, `android.hardware.camera.any` et
`android.hardware.camera.autofocus` sont déclarés non obligatoires. `CAMERA`
reste demandée à l'exécution uniquement si l'utilisateur choisit le scan.
`android:allowBackup="false"` est conservé.

### Réglages Android et relecture de `MainActivity`

Le canal `bookshelf/app_settings` traite la méthode `openAppSettings` dans
`MainActivity.kt`. Il ouvre
`Settings.ACTION_APPLICATION_DETAILS_SETTINGS` avec l'URI construite depuis le
`packageName` courant. `ActivityNotFoundException` est convertie en erreur de
plateforme `settings_unavailable` ; l'appel Dart la laisse remonter à
`_runAction`, qui affiche l'écran d'erreur technique existant. La relecture
n'a révélé aucun défaut nécessitant une modification native. Le code ne
demande ni permission ni accès caméra supplémentaire.

L'identifiant de base Android est
`io.github.thelastecho.bookshelf` et la variante debug ajoute `.debug`.
L'utilisation de `packageName` à l'exécution ouvre donc les réglages de
l'application debug installée, `io.github.thelastecho.bookshelf.debug`, comme
ceux de la version release.

## Épingles transitives

Les versions postérieures au 17/12/2026 ont été refusées au profit des
versions stables suivantes :

| Paquet | Refusé | Épinglé | Retrait possible |
| --- | --- | --- | --- |
| `archive` | 4.8.3, 26/12/2026 | 4.7.1 | 09/01/2027 |
| `camera_android_camerax` | 0.7.6+5, 23/12/2026 | 0.7.6+4 | 06/01/2027 |
| `camera_avfoundation` | 0.11.1+1, 30/12/2026 | 0.11.1 | 13/01/2027 |
| `image` | 4.15.1, 26/12/2026 | 4.13.1 | 09/01/2027 |
| `image_picker_android` | 0.8.13+26, 23/12/2026 | 0.8.13+25 | 06/01/2027 |

## Taille, build et CI

Le moteur C++ de flutter_zxing est compilé par un hook natif. Pour le build
Android, le compilateur clang fourni par le NDK suffit ; CMake n'est pas requis.
Le runner CI doit disposer du SDK Android et du NDK utilisés par Flutter,
notamment de clang. L'analyse Dart seule n'a pas besoin de compiler le moteur,
mais un build Android le compile et échouera si le NDK manque. L'APK release
non signé observé mesure 75,08 Mio. Aucun téléchargement réseau ni aucune clé
de signature n'est ajouté au dépôt.
