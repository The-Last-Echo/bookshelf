# ADR 0023 : statistiques de la bibliothèque

- **Statut :** accepté
- **Date :** 2026-12-12

## Décisions

- L’écran en lecture seule présente le total d’œuvres et leur statut, les
  lectures terminées par année, la moyenne des notes affichées, les pages lues,
  les cinq genres les plus présents et les prêts ou emprunts en cours ou en
  retard.
- Les statistiques sont calculées localement à la demande à partir des données
  actives. Les relectures comptent séparément ; les fins sans date vont dans
  « Année inconnue ». Les notes suivent `displayedRatingForWork` et les pages
  réutilisent la résolution existante des éditions liées aux lectures.
- Aucune statistique n’est stockée et aucune dépendance n’est ajoutée.
- L’écran est accessible par l’icône Statistiques de la barre d’actions de la
  bibliothèque, sans onglet de navigation dédié.
