# ADR 0022 : modification et suppression des éditions et exemplaires

- **Statut :** accepté
- **Date :** 2026-12-12

## Décisions

- Une édition se modifie uniquement sur les champs saisis par le formulaire
  d’ajout : ISBN, éditeur, nombre de pages et langue. Les champs vides suivent
  les mêmes règles que lors de l’ajout. Un ISBN normalisé déjà utilisé par une
  autre édition active provoque une erreur typée du dépôt avant toute écriture.
- Un exemplaire se modifie sur son état, sa date et son prix d’achat ainsi que
  son lieu d’achat. L’origine, la devise et les données de prêt ou d’emprunt ne
  sont pas modifiables depuis ce formulaire ; elles restent gérées par l’écran
  des prêts. L’état est également proposé lors de l’ajout d’un exemplaire.
- La suppression d’un exemplaire renseigne `deleted_at` et conserve sa ligne.
  Elle est refusée par une erreur typée si un prêt ou un emprunt non rendu est
  encore actif.
- La suppression d’une édition, dans une transaction unique, renseigne
  `deleted_at` sur l’édition et ses exemplaires actifs. Elle est refusée si un
  prêt ou un emprunt est actif sur l’un des exemplaires, ou si cette édition
  est la dernière édition active du livre ; dans ce dernier cas, il faut
  supprimer le livre.
- L’horodatage de suppression de l’édition est partagé avec ses exemplaires
  supprimés par l’opération. La restauration réactive l’édition et uniquement
  les exemplaires dont `deleted_at` correspond exactement à cet horodatage.
  Pour éviter une collision avec des exemplaires déjà supprimés, cet horodatage
  est à la seconde et avance d’une seconde si cette valeur existe déjà sous
  l’édition. `updated_at` conserve l’instant fourni par l’horloge. Un exemplaire
  restauré seul ne restaure que sa propre ligne. Les conflits d’ISBN à la
  restauration et la suppression de l’édition parente produisent des erreurs
  typées.
- Les lectures, progressions et historiques de prêts sont conservés. Les
  éditions et exemplaires supprimés ne comptent plus dans les exemplaires
  possédés ou les filtres de possession ; l’historique de lecture et les prêts
  rendus restent consultables.

## Limites

Un livre sans édition est déjà autorisé par le modèle et peut être créé sans
édition. Cette décision interdit toutefois de supprimer sa dernière édition
active ; elle ne change pas les parcours de création existants. Aucun
changement de schéma ni dépendance n’est requis.
