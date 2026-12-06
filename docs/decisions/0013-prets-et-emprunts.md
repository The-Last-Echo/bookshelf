# ADR 0013 : prêts et emprunts

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Les tables `loans` et `copies` existent dans le schéma v3. Les colonnes
permettent de conserver le sens du prêt, le nom libre de la personne, les dates
de début, de retour prévu et de retour effectif, ainsi que l'historique par
exemplaire. Cette évolution n'ajoute ni table ni dépendance.

La possession et le suivi de lecture sont indépendants : une œuvre reste lisible
qu'un exemplaire soit possédé, prêté, emprunté ou rendu.

## Décisions

- Un prêt « prêté » (`lent`) ne peut être créé que sur un exemplaire possédé,
  non supprimé, sans prêt en cours. Un prêt est en cours tant que sa date de
  retour est absente et qu'il n'est pas supprimé.
- Un emprunt (`borrowed`) est créé avec son exemplaire, dans la même
  transaction. Un exemplaire emprunté possède toujours cet emprunt initial.
- Un seul prêt en cours par exemplaire est garanti par le dépôt. La base ne
  porte pas de contrainte d'unicité partielle : une telle contrainte demanderait
  une migration et devra être réévaluée avec la synchronisation.
- Le nom de la personne est libre, obligatoire et nettoyé des espaces autour.
  Aucun répertoire de contacts n'est ajouté.
- Les dates sont calendaires, stockées à minuit en UTC et relues sans
  conversion en heure locale. La date d'aujourd'hui vient de l'horloge
  injectable en heure locale. Le début et le retour effectif ne peuvent pas
  être futurs ; le retour prévu ne peut pas précéder le début ; le retour
  effectif ne peut pas précéder le début.
- Un prêt est en retard si son retour prévu est strictement antérieur à
  aujourd'hui. La date prévue d'une œuvre est la plus proche parmi ses prêts en
  cours.
- Un prêt rendu sur un exemplaire emprunté reste dans la base pour l'historique
  et les lectures. Cet exemplaire n'est alors plus en possession et ne peut
  être ni prêté ni ré-emprunté ; un nouvel emprunt du même livre crée un nouvel
  exemplaire emprunté.
- Les indicateurs de possession sont calculés depuis les exemplaires actifs et
  leurs prêts : possession, prêt en cours, emprunt en cours, retard et œuvres
  dont tous les exemplaires actifs sont des emprunts rendus.
- La liste de la bibliothèque inclut les noms des personnes des prêts en cours
  dans la recherche et observe les modifications des prêts.
- Les prêts `lent` peuvent être supprimés doucement. Un emprunt ne peut pas
  être supprimé ; aucun ré-emprunt du même exemplaire n'est proposé.

## Limites

- Les rappels et notifications sont hors périmètre ; ils nécessiteraient
  d'étudier une dépendance et les permissions Android.
- Aucun contact n'est créé ou conservé séparément du nom attaché au prêt.
- L'unicité des prêts en cours reste applicative jusqu'à une décision ultérieure
  tenant compte de la synchronisation.
