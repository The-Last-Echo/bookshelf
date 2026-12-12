# ADR 0021 : écran de recherche en ligne

- **Statut :** accepté
- **Date :** 2026-12-12

## Décisions

- La recherche propose une saisie unique, interprétée comme ISBN valide ou
  comme texte. Elle ne s'exécute qu'à la validation explicite.
- Au premier usage, l'accord active le réglage général et les deux sources.
  Les sources restent réglables individuellement dans « Sources en ligne ».
- L'aperçu n'utilise aucune couverture. Les métadonnées restent en mémoire et
  ne sont préremplies dans le formulaire qu'après le choix de l'utilisateur ;
  rien n'est écrit dans la bibliothèque avant la validation du formulaire.
- Le formulaire ne reprend que les champs qu'il possède et peut représenter :
  titre, auteurs, ISBN-13, éditeur, nombre de pages, langue et description.
  Les sujets ne sont pas assimilés à des genres, et les champs sans équivalent
  ne sont pas ajoutés.

Cette interface réutilise le service existant et ne modifie ni le schéma ni la
sauvegarde.
