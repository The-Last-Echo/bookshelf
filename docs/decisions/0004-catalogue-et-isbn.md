# ADR 0004 : catalogue et ISBN

- **Statut :** accepté
- **Date :** 2026-12-05

## Décisions

- Les ISBN sont normalisés et stockés en ISBN-13. Les ISBN-10 valides sont
  convertis en ISBN-13 ; les ISBN invalides produisent une erreur typée. Un
  ISBN absent ou vide reste absent, notamment pour les livres anciens.
- Les auteurs et les genres sont réutilisés si leur nom correspond après
  suppression des espaces autour et comparaison sans tenir compte de la casse.
- La création d’une œuvre et de ses associations, de son édition optionnelle
  et de son exemplaire optionnel est atomique. L’édition et l’exemplaire sont
  toujours rattachés aux identifiants créés dans cette transaction ; leurs
  brouillons ne contiennent donc pas de clé étrangère.
