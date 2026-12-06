# ADR 0006 : fiche et gestion d'un livre

- **Statut :** accepté
- **Date :** 2026-12-06

## Contexte

Une œuvre peut avoir plusieurs éditions, et chaque édition plusieurs
exemplaires. La bibliothèque doit présenter ces données ensemble sans confondre
les métadonnées d'une édition et les informations d'achat d'un exemplaire.

## Décisions

- `WorkDetail` rassemble une œuvre et ses éditions ; chaque édition détaillée
  porte uniquement ses exemplaires non supprimés. Le dépôt expose cette vue par
  un flux `watchWork(id)` qui observe aussi les changements d'éditions et de
  copies.
- Le domaine reste indépendant de Flutter et de Drift. Le dépôt réalise les
  insertions d'exemplaires et d'éditions dans des transactions ; une édition
  avec son exemplaire facultatif est insérée atomiquement.
- La modification réutilise le formulaire de livre en mode édition. Le dépôt
  conserve la réutilisation des auteurs et genres par nom normalisé et évite
  les associations en double.
- La fiche est accessible depuis la liste par l'identifiant de l'œuvre. Les
  données d'édition et d'achat nulles ne sont pas présentées comme des valeurs
  fictives.
- La suppression d'une œuvre reste douce. Le message après suppression propose
  de restaurer l'œuvre avec `restoreWork(id)`.
- Un ISBN déjà présent propose d'ajouter un exemplaire à l'édition existante,
  de créer quand même une œuvre, ou d'annuler.
- Aucune modification du schéma ni nouvelle dépendance n'est requise.

## Conséquences

Les ajouts d'éditions et de copies sont des opérations du dépôt ; l'interface ne
lit ni n'écrit directement dans la base. Les routes de modification et d'ajout
d'édition restent sous `/library/:workId`, et la route de la fiche peut être
ouverte directement à partir de son identifiant.
