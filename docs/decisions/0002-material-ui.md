# ADR 0002 : Adoption de `material_ui`
- **Statut :** accepté
Flutter déprécie `package:flutter/material.dart` au profit du package officiel `material_ui`.
Bookshelf adopte `material_ui` pour ses widgets Material et retire les imports dépréciés.
Aucun diagnostic n'est ignoré ; les dépendances restent limitées à la liste autorisée d'AGENTS.md.
