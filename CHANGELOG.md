# Journal des modifications

## [Non publié]

### Ajouté

### Modifié

### Corrigé

## [0.2.0] - 2027-01-01

Cette version ajoute le scan d’ISBN par caméra et corrige le démarrage.

### Ajouté

- Le code-barres d’un livre peut être scanné avec la caméra, depuis l’ajout d’un
  livre ou la recherche en ligne, pour renseigner son ISBN. La lecture se fait
  sur le téléphone, rien n’est enregistré ni envoyé ; les codes qui ne sont pas
  un ISBN sont signalés sans interrompre le scan.

### Modifié

- Les composants internes de l’application ont été mis à jour (aucun changement
  visible).

### Corrigé

- Le démarrage n’affiche plus de flash gris.

## [0.1.0] - 2026-12-13

Première version publique de Bookshelf, en pré-version : une bibliothèque
personnelle de livres papier, hors ligne, sans compte, sans publicité et sans
collecte de données.

Pas encore disponibles : scan d’ISBN par caméra, couvertures et rappels de prêt.

### Ajouté

- Ajout manuel d’un livre avec validation de l’ISBN ; un ISBN déjà présent
  permet d’ajouter un exemplaire au livre existant ou de créer quand même une
  nouvelle œuvre.
- Recherche en ligne facultative (BnF et Open Library) : désactivée par défaut,
  elle demande votre accord à la première utilisation et affiche un aperçu avant
  de préremplir le formulaire d’ajout.
- Fiche d’un livre : auteurs, genres, résumé, plusieurs éditions et plusieurs
  exemplaires, avec modification et suppression annulable.
- Suivi de lecture : commencer, progression, terminer, abandonner, note en
  demi-étoiles, relectures et historique. Un livre peut être marqué comme lu avec
  une date de fin au jour, au mois, à l’année ou inconnue.
- Prêts et emprunts d’exemplaires, avec signalement des retards.
- Collections et favoris.
- Bibliothèque avec recherche insensible aux accents, filtres (statut, genre,
  note, possession, collections, favoris) et plusieurs tris.
- Statistiques locales : lectures par année, note moyenne, pages lues, genres
  les plus présents, prêts et retards.
- Sauvegarde, vérification et restauration de la bibliothèque au format JSON,
  avec sauvegardes de sécurité avant chaque restauration. L’export n’est pas
  chiffré.
- Thèmes clair et sombre, avec choix Système, Clair ou Sombre dans les réglages,
  palette vert forêt et nouvelle icône.

### Modifié

- Les données de l’application ne sont pas sauvegardées automatiquement sur le
  compte Google : l’export de sauvegarde permet de les conserver ou de changer
  de téléphone.
