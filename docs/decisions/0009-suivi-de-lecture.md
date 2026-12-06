# ADR 0009 : suivi de lecture

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Les tables `readings` et `reading_progress` existent déjà dans le schéma v2.
Le suivi de lecture doit rester indépendant de la possession : une œuvre peut
être lue même si son seul exemplaire est emprunté. Cette décision n'ajoute ni
colonne ni table.

## Décisions

- Une lecture appartient à une œuvre (`work_id`). `copy_id` est renseigné
  uniquement si l'œuvre possède exactement un exemplaire non supprimé ; dans
  les autres cas, il reste `NULL`. Un exemplaire emprunté compte comme
  exemplaire.
- Une seule lecture non supprimée peut être `in_progress` par œuvre. Après la
  fin ou l'abandon, une nouvelle lecture peut commencer. Les lectures
  précédentes restent dans l'historique ; leur suppression est douce.
- Chaque progression est une nouvelle ligne immuable de `reading_progress`.
  La dernière est celle dont `recorded_at` est le plus récent ; une égalité est
  départagée par l'ordre d'insertion. Terminer ou abandonner une lecture
  n'ajoute aucune progression.
- Les pages sont résolues depuis l'édition de l'exemplaire lié à la lecture.
  À défaut d'un nombre de pages positif disponible, le nombre de pages de
  l'unique édition non supprimée de l'œuvre est utilisé ; sinon, le nombre de
  pages est inconnu et aucun pourcentage n'est calculé. Le pourcentage est
  plafonné à 100.
- `finished_at` contient la date de fin aussi bien pour une lecture terminée
  que pour une lecture abandonnée.
- La note (`rating_half_stars`, de 1 à 10 ou `NULL`) appartient à la lecture.
  La note affichée pour l'œuvre est celle de la lecture terminée et notée la
  plus récente, triée par date de fin, puis date de début, puis date de création.
  Une lecture abandonnée ou sans note n'est pas retenue.
- Les dates de début et de fin sont des dates calendaires : elles sont stockées
  en `DateTime.utc(année, mois, jour)` à minuit et relues sans conversion en
  heure locale. Les instants (`recorded_at`, `created_at`, `updated_at`) sont
  stockés en UTC réel. La date d'aujourd'hui est calculée à partir de l'horloge
  injectable en heure locale.
- Les dates de début et de fin ne peuvent pas être dans le futur ; la date de
  fin ne peut pas précéder celle du début.

## Limite levée par l'ADR 0011

La migration v3 décrite par l'ADR 0011 rend `started_at` facultatif et ajoute
la précision de `finished_at`. Une lecture terminée peut ainsi être enregistrée
sans date de début et avec une date de fin inconnue, annuelle, mensuelle ou
quotidienne.
