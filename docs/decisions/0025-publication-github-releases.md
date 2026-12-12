# ADR 0025 : publication sur GitHub Releases

- **Statut :** accepté
- **Date :** 2026-12-12

## Décisions

- Le canal de distribution principal de la V1 est GitHub Releases. Un tag
  `vX.Y.Z` construit un APK Android universel signé et un fichier de somme
  SHA-256. La release est créée en brouillon et le propriétaire la relit puis
  la publie manuellement dans l'interface GitHub. Aucun tag n'est créé par le
  workflow. Le déclenchement manuel ne publie rien et conserve l'APK vérifié
  uniquement comme artefact de l'exécution.
- Le type de build Android `release` ne réutilise jamais la clé debug. Gradle
  lit d'abord `android/key.properties` (`storeFile`, `storePassword`,
  `keyAlias`, `keyPassword`), puis les variables d'environnement
  `ANDROID_KEYSTORE_FILE`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` et
  `ANDROID_KEY_PASSWORD`. Une configuration partielle échoue explicitement ;
  en l'absence de toute configuration, l'APK release reste non signé. Un
  avertissement explicite est affiché pendant `assembleRelease` dans ce cas ;
  un contrôle de signature obligatoire dans le workflow empêche la création
  d'une release à partir d'un APK non signé ou signé avec le certificat debug.
- Le workflow restaure le keystore uniquement dans le dossier temporaire du
  runner à partir des secrets `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` et `ANDROID_KEY_PASSWORD`.
  Le fichier est supprimé après le build ; aucune valeur n'est passée en
  argument de commande ni enregistrée dans le dépôt.
- Le tag doit correspondre exactement à la partie X.Y.Z de `pubspec.yaml`
  (avant `+`). Les notes proviennent de la section correspondante de
  `CHANGELOG.md`, puis sont complétées par le SHA-256. L'absence de cette
  section bloque la publication.
- La permission `android.permission.INTERNET` est déclarée dans le manifeste
  principal afin que les recherches en ligne déjà proposées par l'application
  fonctionnent aussi en release. Elle était jusque-là présente seulement dans
  les variantes debug et profile. Aucune autre permission ni politique réseau
  n'est modifiée.
- Les pièces jointes de la release sont uniquement
  `bookshelf-X.Y.Z.apk` et `bookshelf-X.Y.Z.apk.sha256`. Les archives du code
  source sont celles générées automatiquement par GitHub.
- Une version dont le numéro majeur est zéro est marquée comme pré-version.
  La création de la release utilise `gh` préinstallé et des permissions
  d'écriture limitées au seul travail de publication ; aucune action tierce de
  publication n'est ajoutée.

## Limites et décisions à venir

- La conservation de la clé de signature et de sa copie de secours incombe au
  propriétaire. La perte ou le remplacement de cette clé empêche de mettre à
  jour une installation existante signée par cette clé.
- F-Droid et le Play Store ne sont pas préparés dans cette décision ; ils
  pourront être évalués ultérieurement sans les empêcher.
- Les choix de distribution futurs, notamment F-Droid et Play Store, restent à
  décider. L'enregistrement des développeurs Android est prévu en 2027.

## Sauvegarde automatique Android

Décision du propriétaire : `android:allowBackup="false"` est déclaré dans le
manifeste principal. Android n'envoie donc plus les données de l'application
vers le compte Google de l'utilisateur ni vers un nouvel appareil, ce qui
respecte le principe « aucune dépendance à Google, aucune collecte ». La
conservation des données passe uniquement par l'export de sauvegarde de
l'application (ADR 0017).
