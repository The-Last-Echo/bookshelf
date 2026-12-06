# ADR 0017 : sauvegarde et restauration

- **Statut :** accepté
- **Date :** 2026-12-06

## Décisions

- La sauvegarde JSON inclut toutes les tables et colonnes du schéma, y compris
  les lignes supprimées en douceur. Son contrat public est décrit dans
  [`backup-format.md`](../backup-format.md).
- La restauration remplace la bibliothèque entière au lieu de fusionner les
  lignes. Elle valide l'intégralité du fichier avant toute écriture puis vide
  les tables enfants avant leurs parents et insère les lignes avec les parents
  avant leurs enfants, dans une transaction unique. Une erreur annule la
  transaction.
- Le fichier n'est pas chiffré. L'accès et le partage du fichier relèvent du
  système de fichiers et de l'utilisateur.
- Les fichiers de couverture ne sont pas inclus ; leur prise en charge est à
  prévoir dans une future version du format.
- Les identifiants et horodatages préservés, ainsi que l'export complet,
  préparent une éventuelle synchronisation, sans mettre en œuvre de
  synchronisation aujourd'hui.
