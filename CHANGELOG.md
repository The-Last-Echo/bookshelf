# Journal des modifications

## [Non publié]

### Ajouté

- Des thèmes clair et sombre permettent de choisir l’apparence de l’application
  dans les réglages.
- Un écran de statistiques locales présente les lectures, les notes, les pages,
  les genres et les prêts.
- La recherche en ligne permet de trouver un livre, d’en prévisualiser les
  informations et de préremplir son formulaire d’ajout.
- Réglages : sources en ligne désactivées par défaut.
- La bibliothèque peut être exportée, vérifiée et restaurée depuis une sauvegarde.
- Les livres peuvent être marqués comme favoris et la bibliothèque peut être
  filtrée pour n’afficher que les favoris.
- Les collections permettent de regrouper des œuvres et de filtrer la bibliothèque.
- La liste de la bibliothèque affiche le statut de lecture et la note, et propose
  des filtres, plusieurs tris et une recherche insensible aux accents.
- Il est possible de marquer un livre comme lu avec une date de fin au jour,
  au mois, à l'année ou inconnue.
- Le suivi de lecture est accessible depuis la fiche d’un livre, avec progression,
  historique et notes en demi-étoiles.
- La bibliothèque permet de rechercher des livres et d'en ajouter manuellement
  avec validation de l'ISBN ; les données sont conservées dans une base locale.
- Les champs facultatifs restent absents lorsqu'ils ne sont pas renseignés ;
  la mise à niveau v2 conserve les informations déjà enregistrées.
- La fiche d'un livre présente ses auteurs, ses genres, son résumé, ses éditions
  et ses exemplaires. Il est possible d'ajouter des exemplaires et des éditions.
- Un ISBN déjà présent permet d'ajouter un exemplaire au livre existant ou de
  créer quand même une nouvelle œuvre.
- Il est possible de prêter, rendre et emprunter des exemplaires ; les retards
  sont signalés et la bibliothèque peut être filtrée selon la possession.
- Depuis la fiche d’un livre, les éditions et les exemplaires peuvent être
  modifiés, supprimés doucement et restaurés ; les prêts en cours et la dernière
  édition sont protégés. L’état d’un exemplaire peut être renseigné lors de
  son ajout et modifié ensuite.

### Modifié

- Les données de l’application ne sont plus sauvegardées automatiquement sur le compte Google ; l’export de sauvegarde permet de les conserver ou de changer de téléphone.
- La nouvelle icône et la palette vert forêt donnent à l’application une
  identité visuelle plus naturelle.
- La base de données est mise à niveau vers la version 4 pour enregistrer les
  favoris des livres.
- La base de données est mise à niveau pour prendre en charge les dates de
  lecture partielles ou inconnues.
- Les livres peuvent être modifiés depuis leur fiche et leur suppression peut
  être annulée depuis le message de confirmation.
- La fiche d’un livre affiche un libellé pour chaque information renseignée ;
  le message de suppression disparaît automatiquement après six secondes.

### Corrigé

- L’export de la progression de lecture fonctionne et les échecs de sauvegarde
  affichent leur étape ainsi que des détails techniques.
- La date d’achat conserve le jour choisi même si elle est reçue avec une heure
  tardive.

## 0.1.0

- Initialisation du projet Android et de sa navigation principale.
