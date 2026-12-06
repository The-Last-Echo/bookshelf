# ADR 0015 : collections personnalisées d’œuvres

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Les tables `collections` et `collection_works` existent déjà dans le schéma.
Elles conservent les dates de création, de mise à jour et de suppression douce.
La fonctionnalité ne modifie pas le schéma et n’ajoute aucune dépendance.

## Décisions

- Une collection regroupe des œuvres, jamais des éditions ni des exemplaires.
  Une œuvre supprimée conserve ses liens et ne compte pas dans les résultats ni
  les compteurs ; restaurer l’œuvre la fait réapparaître dans ses collections.
- Le nom est nettoyé des espaces périphériques, obligatoire et limité à
  60 caractères. Il est unique parmi les collections actives, sans distinction
  de casse ni d’accents, en réutilisant la normalisation de recherche.
- L’unicité d’un lien actif entre œuvre et collection est garantie par le dépôt,
  pas par une contrainte de base. Le dépôt réactive le lien supprimé lorsqu’une
  œuvre est ajoutée de nouveau à la même collection ; les changements de liens
  sont atomiques.
- Supprimer une collection est une suppression douce et réversible. Les liens
  et les œuvres ne sont pas supprimés ; restaurer la collection rend ses liens
  à nouveau visibles.
- Les collections sont triées par nom. Il n’existe pas d’ordre manuel et la
  liste ne propose pas de sélection multiple.
- Le filtre de collections correspond aux œuvres présentes dans au moins une
  des collections sélectionnées. Il se combine avec les autres filtres selon
  leurs règles existantes.

## Conséquences

Les compteurs et les associations sont calculés par les dépôts. Les flux de
collection et de bibliothèque observent les changements des œuvres, liens et
collections. Aucune migration Drift n’est nécessaire.
