# ADR 0016 : œuvres favorites

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

La bibliothèque permet déjà de rechercher et de filtrer les œuvres. Il est
utile de pouvoir distinguer rapidement les livres que l’utilisateur souhaite
retrouver, sans modifier la notion d’appartenance à une collection.

## Décisions

- Le schéma v4 ajoute `works.is_favorite`, booléen NOT NULL avec `false` par
  défaut. La migration v3 vers v4 ajoute la colonne à la table existante ; elle
  ne recrée pas `works`. Cette colonne est ajoutée avant les anciennes
  migrations de v1/v2, car celles-ci recréent `works` : l’ajout anticipé permet
  à Drift de copier également ce nouveau champ sans modifier ces migrations.
  Les œuvres existantes ne deviennent pas favorites.
- Le domaine expose l’état par `Work.isFavorite` et `LibraryItem.isFavorite`.
  Le dépôt refuse de modifier une œuvre absente ou supprimée, met à jour
  `updated_at` lors d’un changement et ne touche pas à l’horodatage si la valeur
  est inchangée. Une suppression douce puis une restauration préserve le
  favori.
- `LibraryQuery.favoritesOnly` ne conserve que les favoris et se combine par ET
  avec les autres filtres. La bibliothèque et les collections utilisent les
  mêmes contrôles et les mêmes règles de filtrage.
- La fiche permet de basculer le favori avec un cœur dans l’en-tête. Le cœur de
  la liste est indicatif et ne permet pas de modifier cet état.
- Les favoris et les autres filtres restent en mémoire uniquement ; leur
  persistance après redémarrage n’est pas introduite.

## Conséquences

Les flux de la bibliothèque et de la fiche observent les changements de
favori. Aucun paquet supplémentaire n’est requis.
