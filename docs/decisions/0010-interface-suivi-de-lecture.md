# ADR 0010 : interface du suivi de lecture

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Les dépôts et les tables de suivi de lecture sont définis par l’ADR 0009.
Cette décision présente le suivi depuis la fiche d’une œuvre sans modifier le
schéma ni rendre la lecture dépendante de la possession d’un exemplaire.

## Décisions

- La fiche observe les lectures via les fournisseurs Riverpod. Elle propose de
  commencer ou de relire, de mettre à jour la page, de terminer avec une note
  facultative, ou d’abandonner après confirmation.
- L’historique est affiché sous les commandes de lecture, du plus récent au plus
  ancien. Une lecture terminée peut voir sa note modifiée ou retirée. La
  suppression reste douce et demande confirmation ; aucune annulation n’est
  proposée.
- La progression et le pourcentage ne sont affichés que si le nombre de pages
  est connu. Les actions de lecture restent disponibles pour un livre emprunté
  ou sans exemplaire.
- La note de l’œuvre reste celle calculée par `displayedRatingForWork` ; une
  lecture terminée sans note ne remplace pas une note antérieure.
- Les dates affichées sont formatées en français par `Strings.formatDate`, à
  partir des mois déclarés dans `lib/core/strings.dart`. Les sélecteurs
  utilisent les localisations françaises et les délégués déjà fournis par
  `material_ui` ; aucune dépendance supplémentaire n’est requise.

## Limites

- Le schéma exige une date de début ; l’interface ne propose donc pas de
  représentation « déjà lu » sans date de début.
- Les indicateurs de lecture sur les éléments de la liste de la bibliothèque
  restent à réaliser ultérieurement.

Cette interface n’entraîne aucune modification du schéma de base de données.
