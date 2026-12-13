# ADR 0026 : identité du build de développement

- **Statut :** accepté
- **Date :** 2026-12-13

## Décision

- Le build Android `debug` reçoit le suffixe d'identifiant `.debug` et le nom
  « Bookshelf (dev) ». Le build `release` conserve l'identifiant
  `io.github.thelastecho.bookshelf` et le nom « Bookshelf ».
- Les deux applications peuvent être installées côte à côte sur un même
  appareil. Android leur attribue des espaces de données distincts, notamment
  des bases locales séparées.
