# ADR 0011 : livres déjà lus

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Une lecture déjà terminée peut être enregistrée alors que sa date de début est
inconnue, et la date de fin peut n'être connue qu'à l'année, au mois ou être
inconnue. Le schéma v2 exigeait une date de début et ne stockait aucune
précision pour la date de fin.

## Décisions

- Le schéma v3 rend `readings.started_at` nullable et ajoute
  `readings.finished_precision`, nullable et limité à `day`, `month` ou `year`.
  `finished_at` et `finished_precision` sont soit tous deux renseignés, soit
  tous deux absents. Une lecture `in_progress` exige toujours `started_at`.
- La migration v2 vers v3 conserve les dates existantes et attribue la
  précision `day` à toute date de fin existante.
- Le domaine représente une date partielle par une année, un mois facultatif et
  un jour facultatif. La date stockée est à minuit UTC au premier jour du
  mois/de l'année lorsque la précision est partielle ; la précision est stockée
  séparément. La date de début reste une date calendaire sans précision.
- « Marquer comme lu » crée dans une transaction une seule lecture `finished`,
  sans ligne de progression. L'opération refuse une date future, une note hors
  de 1 à 10 demi-étoiles, une date de début postérieure au dernier jour de la
  période de fin et une œuvre ayant déjà une lecture en cours.
- `finishReading` et `abandonReading` conservent leur comportement : ils
  enregistrent une date exacte de précision `day`.
- Pour les statistiques annuelles futures, une lecture compte quelle que soit
  la précision de sa date de fin. Pour les statistiques mensuelles, elle ne
  compte que si cette précision est `month` ou `day`. Pour les statistiques
  quotidiennes (pages par jour), elle ne compte que si elle est `day`.

## Limites

- Aucune date existante n'est modifiée par la migration.
- La date de début n'a pas de précision distincte : elle reste soit un jour
  exact, soit inconnue.
- Cette décision ne met pas en œuvre de statistiques.
