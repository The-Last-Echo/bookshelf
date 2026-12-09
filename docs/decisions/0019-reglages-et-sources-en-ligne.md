# ADR 0019 : réglages et sources en ligne

- **Statut :** accepté
- **Date :** 2026-12-08

## Décisions

- Les réglages sont conservés dans une table clé/valeur `app_settings`. Toute
  lecture et écriture passe par `SettingsRepository` ; une clé absente utilise
  son défaut. Les clés inconnues sont conservées sans transformation.
- La recherche en ligne est désactivée par défaut. Les sources Open Library et
  BnF sont activées par défaut, mais ne sont utilisables que si le réglage
  général et le réglage de la source sont activés. Aucun accès réseau n'est
  ajouté dans cette évolution.
- Les sauvegardes sont au format 2 et contiennent les réglages. Les sauvegardes
  au format 1 restent importables sans réglages. Toute restauration force
  `online_lookup_enabled` à `false` dans la transaction de remplacement ; les
  autres réglages sont restaurés.
- Il n'y a pas de modules téléchargeables : Flutter compile le code à l'avance
  et les magasins d'applications interdisent le code téléchargé.
- Le vérificateur de migration a été régénéré avec la procédure de l'ADR 0005.
  Les snapshots conservent les ajustements manuels prescrits par cet ADR
  (types `TableInfo`, getters `quoteText`/`noteText`, constructeurs et helper).
