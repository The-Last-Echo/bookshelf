# ADR 0014 : interface des prêts et emprunts

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Le domaine et les dépôts de prêts et d'emprunts sont définis par l'ADR 0013.
Cette décision décrit leur intégration aux parcours de la fiche du livre,
d'ajout d'exemplaires et de la bibliothèque, sans modifier le schéma ni ajouter
de dépendance.

## Décisions

- La fiche présente chaque exemplaire, son origine, sa situation, les dates de
  prêt et de retour prévues, ainsi qu'un indicateur visible de retard. Elle
  propose de prêter un exemplaire possédé, de rendre un prêt ou un emprunt, de
  modifier un retour prévu et de supprimer un prêt `lent` après confirmation.
  Les emprunts ne proposent pas de suppression.
- L'historique de l'œuvre est fourni par le dépôt, dans son ordre chronologique
  décroissant. Les noms de personnes sont saisis librement avec des suggestions
  provenant des noms déjà utilisés ; aucun répertoire de contacts n'est ajouté.
- Un exemplaire ajouté peut être possédé ou emprunté. Un emprunt exige une
  personne et une date de début ; le retour prévu est facultatif. Pour un
  emprunt, les informations d'achat ne sont ni demandées ni conservées.
  La création et l'emprunt restent atomiques selon l'ADR 0013.
- La liste de la bibliothèque utilise les indicateurs calculés par le domaine.
  Les badges sont ordonnés par priorité : « En retard », prêté/emprunté avec
  la personne et la date prévue la plus proche, puis « Rendu ». Deux badges au
  maximum sont affichés par œuvre. Le filtre de possession utilise une
  sélection multiple et correspond à au moins un indicateur choisi.
- Les écrans passent par les fournisseurs Riverpod. Les dates affichées
  utilisent le format français existant et l'horloge injectable.
- Le suivi de lecture reste indépendant de la possession : un exemplaire
  emprunté ou rendu ne change pas les actions de lecture de l'œuvre.

## Conséquences

- Aucun changement de schéma, migration ou dépendance n'est nécessaire.
- Les rappels et notifications restent hors périmètre ; leur ajout demanderait
  d'étudier une dépendance et les permissions Android.
- Les limites de l'ADR 0013 demeurent : un emprunt ne peut pas être supprimé
  et un exemplaire emprunté rendu ne peut pas être ré-emprunté.
