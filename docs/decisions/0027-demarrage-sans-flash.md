# ADR 0027 : démarrage sans flash

- **Statut :** accepté
- **Date :** 2026-12-13

## Cause

Le fond gris affiché pendant le chargement de l'apparence ne correspondait pas
au thème clair ou sombre. Le fond de lancement natif Android pouvait également
différer de la surface Flutter.

## Décisions

- Pendant le chargement, Flutter utilise la surface du thème correspondant à
  la luminosité actuelle du système, sans afficher de `MaterialApp`
  intermédiaire.
- Les fenêtres de lancement Android reprennent cette surface via les
  ressources `values` et `values-night`. Android 12+ utilise les mêmes couleurs
  pour l'arrière-plan du splash système.
- Un test compare les couleurs des ressources natives aux surfaces des thèmes
  Flutter afin de détecter toute désynchronisation.

## Limite connue

Si l'utilisateur choisit un mode différent de celui du système, un changement
de couleur peut subsister au lancement. Cette différence n'est pas résolue par
une dépendance supplémentaire.
