# ADR 0012 : enrichissement de la liste de la bibliothèque

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Les œuvres, leurs relations avec les auteurs et les genres, les éditions ainsi
que l'historique de lecture sont déjà stockés. La liste peut donc présenter ces
informations sans modifier le schéma ni ajouter de dépendance.

## Décisions

- Le statut est calculé par œuvre sur ses lectures non supprimées. Une lecture
  `in_progress` donne « En cours » en priorité ; à défaut, une lecture
  `finished` donne « Lu », puis une lecture `abandoned` donne « Abandonné ».
  Sans lecture correspondante, le statut est « Non lu ». Une relecture en cours
  prime donc sur les lectures terminées de l'historique.
- La note affichée réutilise `displayedRatingForWork`. La progression et son
  pourcentage viennent de la lecture en cours et de sa progression la plus
  récente ; le pourcentage n'est présenté que si le nombre de pages est connu.
  La date de dernière lecture est la date de fin stockée de la lecture terminée
  la plus récente, si cette date est connue.
- Les statuts sélectionnés se combinent avec un ET ; les genres sélectionnés se
  combinent avec un OU (au moins un genre choisi doit correspondre). La note
  minimale est une valeur entière de 1 à 10 demi-étoiles et exclut les œuvres
  sans note.
- Le filtrage et le tri s'effectuent en mémoire. La taille visée est de quelques
  milliers d'œuvres ; les tables existantes sont observées par le dépôt et les
  éléments sont recalculés à chaque changement. Cette échelle évite une requête
  SQL de filtrage spécifique et garde les fonctions de sélection testables dans
  le domaine.
- La recherche découpe le texte en mots ; chacun doit être trouvé dans le titre,
  un auteur, un genre ou l'ISBN. La comparaison ignore la casse et les accents
  latins courants via une normalisation écrite dans le domaine, sans dépendance.
  Les ISBN sont normalisés avec la fonction existante, ce qui permet notamment
  de rechercher un ISBN-13 stocké avec son ISBN-10.
- Les tris proposés sont titre A-Z, titre Z-A, ajout récent, meilleure note et
  lecture récente. Une note ou une date de lecture absente reste toujours après
  les valeurs présentes ; les égalités sont départagées par titre puis par
  identifiant.

## Limites

- Le tri par auteur n'est pas proposé, car l'ordre des auteurs n'est pas stocké.
- Les filtres et le tri ne sont conservés qu'en mémoire et sont réinitialisés au
  redémarrage. La persistance des réglages pourra être ajoutée ultérieurement.
- Les résultats sont recalculés en mémoire à chaque changement ; cette approche
  est destinée à quelques milliers de livres, pas à une bibliothèque de taille
  illimitée.

Cette décision n'entraîne aucune modification du schéma de base de données ni
ajout de dépendance.
