# Préparer et publier une version Android

La V1 de Bookshelf est distribuée depuis GitHub Releases. La fabrication de
l'APK est automatisée ; la release reste un brouillon jusqu'à ce que vous la
publiiez vous-même sur GitHub.

## Version de développement et version release

Les versions de développement (« Bookshelf (dev) ») et release (« Bookshelf »)
peuvent coexister sur le même appareil ; chacune conserve ses propres données
et sa propre base. Si une ancienne version de développement est installée avec
l'identifiant sans suffixe utilisé par la release, exportez une sauvegarde,
puis désinstallez cette ancienne version avant la première installation de la
release.

## 1. Créer et sauvegarder la clé de signature

La clé de signature identifie durablement les APK officiels. Gardez-la secrète
et sauvegardez-la avant toute publication : sans elle, vous ne pourrez plus
mettre à jour les installations signées avec cette clé.

Sur un ordinateur où Java est installé, ouvrez un terminal et créez un dossier
privé hors du dépôt, par exemple `~/bookshelf-signing`. Ne mettez jamais la
clé dans le dossier du projet ni dans un service de partage public. Créez la
clé avec :

```sh
mkdir -p "$HOME/bookshelf-signing"
keytool -genkeypair -v \
  -keystore "$HOME/bookshelf-signing/bookshelf-upload.jks" \
  -alias bookshelf \
  -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` vous pose plusieurs questions :

1. **Mot de passe du keystore** : protège le fichier entier. Choisissez un mot
   de passe fort, unique, et enregistrez-le dans Bitwarden. Quand la saisie
   n'affiche aucun caractère, c'est normal.
2. **Nom et prénom, unité, organisation, ville, région et code pays** :
   informations d'identité inscrites dans le certificat. Répondez selon votre
   situation ; elles ne déterminent pas le nom affiché de l'application.
3. **Confirmation des informations** : répondez `yes` si elles sont correctes.
4. **Mot de passe de la clé** : répondez Entrée pour réutiliser le mot de
   passe du keystore. Si vous choisissez un mot de passe distinct, conservez-le
   aussi dans Bitwarden.

Conservez dans Bitwarden le fichier `bookshelf-upload.jks` (en pièce jointe
sécurisée) et les quatre valeurs nécessaires : chemin du fichier, mot de passe
du keystore, alias `bookshelf` et mot de passe de la clé. Faites aussi une
copie du fichier sur un support chiffré qui reste hors de cet ordinateur,
rangé en lieu sûr. Vérifiez que cette copie est lisible avant de supprimer
l'original. Ne transmettez jamais la clé ou ses mots de passe dans une issue,
un courriel ou une conversation.

## 2. Ajouter les secrets GitHub

Dans le dépôt GitHub :

1. Ouvrez **Settings**.
2. Dans **Security**, ouvrez **Secrets and variables**, puis **Actions**.
3. Dans **Repository secrets**, choisissez **New repository secret**.
4. Créez successivement les secrets suivants, en respectant exactement leur
   nom :
   - `ANDROID_KEYSTORE_BASE64` : contenu du keystore encodé en base64 ;
   - `ANDROID_KEYSTORE_PASSWORD` : mot de passe du keystore ;
   - `ANDROID_KEY_ALIAS` : alias choisi lors de la création (ici `bookshelf`) ;
   - `ANDROID_KEY_PASSWORD` : mot de passe de la clé.

Pour obtenir la valeur base64 du fichier, utilisez le terminal :

```sh
base64 -w 0 "$HOME/bookshelf-signing/bookshelf-upload.jks"
```

Sur macOS, dont `base64` ne connaît pas `-w`, utilisez :

```sh
base64 "$HOME/bookshelf-signing/bookshelf-upload.jks" | tr -d '\n'
```

Copiez toute la ligne comme valeur de `ANDROID_KEYSTORE_BASE64`, puis
enregistrez le secret. GitHub ne permet pas de relire la valeur après
l'enregistrement ; en cas d'erreur, remplacez-la. Ne mettez pas de secret dans
un fichier du dépôt. Le workflow masque les valeurs pendant l'exécution,
restaure temporairement le keystore dans le runner GitHub, puis le supprime.

Pour une compilation locale, Gradle accepte aussi `android/key.properties` :

```properties
storeFile=/chemin/absolu/vers/bookshelf-upload.jks
storePassword=mot-de-passe-du-keystore
keyAlias=bookshelf
keyPassword=mot-de-passe-de-la-cle
```

Ce fichier est ignoré par Git. Ne le partagez pas et supprimez-le quand vous
n'en avez plus besoin. S'il existe, il est prioritaire sur les variables
d'environnement `ANDROID_KEYSTORE_FILE`, `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS` et `ANDROID_KEY_PASSWORD`. Une configuration partielle
fait échouer le build. Sans aucune configuration, Gradle affiche que l'APK
release sera non signé et ne le signe pas avec la clé debug.

## 3. Préparer les numéros et les notes de version

Dans `pubspec.yaml`, augmentez le numéro après `+` à chaque publication, même
si le numéro de version X.Y.Z ne change pas. Par exemple :

```yaml
version: 0.1.1+2
```

Le numéro X.Y.Z (`0.1.1`) doit correspondre exactement au tag Git ; le nombre
après `+` (`2`) est le compteur de build Android et doit toujours augmenter.

Mettez aussi à jour la constante `appVersion` de `lib/core/app_info.dart` avec
la même valeur complète (par exemple `0.1.1+2`) : elle est utilisée dans le
User-Agent des recherches en ligne, et le test `app_info_test.dart` échoue si
elle diffère de `pubspec.yaml`.

Dans `CHANGELOG.md` :

1. Renommez l'en-tête `## [Non publié]` en
   `## [X.Y.Z] - AAAA-MM-JJ`, avec la version et la date de publication.
2. Gardez sous cet en-tête les rubriques Keep a Changelog
   (`Ajouté`, `Modifié`, `Corrigé`) et les changements destinés aux utilisateurs.
3. Ajoutez au-dessus un nouvel en-tête `## [Non publié]` avec ses rubriques
   vides pour les travaux futurs.

Le workflow échoue si le tag ne correspond pas à `pubspec.yaml` ou si
`CHANGELOG.md` ne contient pas la section de cette version.

## 4. Tester sans créer de release

Avant de créer un tag, ouvrez l'onglet **Actions** du dépôt, sélectionnez
**Android release**, puis **Run workflow** et confirmez avec **Run workflow**.
Cette exécution :

- installe les dépendances, vérifie le code généré, analyse le projet et lance
  les tests dans trois fuseaux horaires ;
- construit un APK release, vérifie sa signature et calcule son SHA-256 ;
- conserve l'APK et son fichier `.sha256` comme artefact de l'exécution.

Le déclenchement manuel ne crée aucune release GitHub. Ouvrez l'exécution
terminée, téléchargez l'artefact `bookshelf-release` et vérifiez-le avant
d'aller plus loin. Le contrôle de version X.Y.Z par rapport au tag ne concerne
que les exécutions déclenchées par un tag.

## 5. Créer le tag et examiner le brouillon

Quand la préparation est prête, créez un tag annoté correspondant exactement à
la version (exemple pour `0.1.1`) puis poussez-le :

```sh
git tag -a v0.1.1 -m "Bookshelf 0.1.1"
git push origin v0.1.1
```

Le workflow reconstruit et revérifie l'application, puis crée une release
GitHub **en brouillon**. Pour une version `0.x.y`, elle est également marquée
**pré-version**. Le workflow ne la publie jamais automatiquement et échoue si
une release existe déjà pour ce tag.

Dans **Releases**, ouvrez le brouillon et vérifiez :

- les notes correspondent à la section `[X.Y.Z]` du journal ;
- les deux seuls fichiers joints sont `bookshelf-X.Y.Z.apk` et
  `bookshelf-X.Y.Z.apk.sha256` (GitHub ajoute à part ses archives du code source) ;
- la case pré-version est activée tant que la version majeure est `0`.

## 6. Vérifier l'APK et publier

Téléchargez l'APK et son fichier `.sha256` depuis le brouillon. Sur un poste
avec Android SDK Build Tools, vérifiez la signature avec `apksigner` :

```sh
apksigner verify --verbose --print-certs bookshelf-X.Y.Z.apk
```

La commande doit réussir. Pour connaître l'empreinte attendue de votre
certificat, affichez-la depuis votre keystore (remplacez le chemin et l'alias
si vous les avez choisis autrement) :

```sh
keytool -list -v \
  -keystore "$HOME/bookshelf-signing/bookshelf-upload.jks" \
  -alias bookshelf
```

Comparez la ligne `SHA256` de `keytool` à `Signer #1 certificate SHA-256
digest` de `apksigner`. Comparez ensuite le SHA-256 de l'APK avec le fichier
fourni :

```sh
sha256sum -c bookshelf-X.Y.Z.apk.sha256
```

Sous macOS, la vérification équivalente est :

```sh
shasum -a 256 -c bookshelf-X.Y.Z.apk.sha256
```

Après votre relecture, publiez manuellement le brouillon depuis l'interface
GitHub.

## Attention à la clé

Changer de clé de signature oblige à désinstaller l'application déjà installée
avant de pouvoir installer l'APK signé avec la nouvelle clé. **Exportez une
sauvegarde de votre bibliothèque avant d'installer un APK signé avec une clé
différente de celle du build de développement.** La désinstallation peut
supprimer les données locales de l'application.
