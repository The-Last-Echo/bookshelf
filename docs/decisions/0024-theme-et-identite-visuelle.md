# ADR 0024 : thème et identité visuelle

- **Statut :** accepté
- **Date :** 2026-12-12

## Décisions

- Les thèmes Material 3 clair et sombre utilisent la graine exacte
  `0xFF2F5D3A`, sans police ajoutée ni couleurs dynamiques Android.
- Le réglage « Apparence » (Système par défaut, Clair, Sombre) est stocké dans
  `app_settings` par une interface dédiée, sans modifier `SettingsRepository`. Sa valeur inconnue est lue comme
  « Système » ; l’export et la restauration existants conservent cette entrée,
  sans changement de schéma ni de format.
- L’application attend la première valeur du réglage avant d’afficher ses
  écrans. Un fond gris neutre est présenté sans enveloppe Material pendant ce
  chargement : aucun thème par défaut ne peut ainsi remplacer brièvement le
  thème sauvegardé.
- L’icône adaptative Android est dessinée en XML vectoriel, avec fond vert
  forêt, livres clairs et couche monochrome pour Android 13+. Les PNG de repli (versions antérieures à l’API 26) sont régénérés depuis `docs/branding/icone.svg`.
- Aucun paquet ou outil de génération d’icône n’est ajouté au projet.
