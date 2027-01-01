# Règles du projet

- Organiser le code par fonctionnalités dans `lib/core`, `lib/data`,
  `lib/domain` et `lib/features/<nom>`.
- L'interface n'accède jamais directement à la base de données.
- Ne pas ajouter de dépendance sans justification écrite.
- Toute logique métier doit avoir des tests unitaires.
- Ne jamais affirmer qu'un test passe sans l'avoir exécuté.
- Ne jamais modifier de fichier hors du périmètre demandé.
- Ne jamais masquer un avertissement ou une erreur du linter (ignore, exclusion)
  sans accord explicite du propriétaire du projet ; signaler le problème à la
  place.
- Ne jamais commiter ni pousser sans demande explicite.
- Tenir CHANGELOG.md à jour. À chaque tâche qui change le comportement visible
  de l'application ou le schéma de la base, ajouter une ligne sous « [Non publié] »
  (format Keep a Changelog : Ajouté, Modifié, Corrigé), en français, du point de
  vue de l'utilisateur. Ne jamais créer de numéro de version : seul le propriétaire
  du projet le fait.
- Ne jamais ajouter de ligne `Co-authored-by` ni de mention d'outil dans les
  messages de commit.
- `lib/domain` n'importe ni Flutter ni Drift.
- Les dates calendaires choisies par l'utilisateur sont stockées comme
  `DateTime.utc(année, mois, jour)` à minuit et relues sans conversion en heure
  locale. Les instants sont stockés en UTC réel ; « aujourd'hui » est déterminé
  depuis l'horloge injectable en heure locale.
- Toute modification du schéma exige une migration Drift et un nouvel export
  dans `drift_schemas/`.
- Toute modification du schéma (table ou colonne) exige de mettre à jour
  l'export et l'import de sauvegarde, `docs/backup-format.md` (avec une
  nouvelle `format_version` si le format change) et leurs tests.
- Tout réglage passe par `SettingsRepository`. Aucun accès réseau sans que
  `OnlineAccessPolicy` l'autorise. Toute nouvelle table exige la mise à jour
  de la sauvegarde.
- Les fichiers de `test/data/database/generated_migrations/` sont générés ;
  toute modification à la main doit être documentée dans l'ADR de la migration.
- Ne jamais ajouter, lire ni demander de clé de signature, de keystore ou de
  secret ; ne jamais en écrire dans le dépôt.
- Toute modification de `.github/` exige l'accord explicite du propriétaire du
  projet.
- La version de `pubspec.yaml` et les tags Git ne sont modifiés que sur demande
  explicite du propriétaire du projet.

## Dépendances autorisées

- `drift` : accès typé à la base SQLite et définition des requêtes.
- `drift_flutter` : intégration de Drift et de SQLite dans l'application Flutter.
- `drift_dev` : génération du code Drift et export des schémas de base de données.
- `build_runner` : exécution des générateurs de code Dart, notamment Drift.
- `uuid` : génération des identifiants UUID v4 des lignes de la base.
- `flutter_riverpod` : gestion de l'état et injection des dépendances.
- `go_router` : déclaration des routes et navigation dans l'application.
- `material_ui` : composants Material de l'interface Flutter.
- `file_picker` : choix d'un fichier JSON de sauvegarde à importer ou à exporter.
- `path_provider` : accès au dossier privé de sauvegardes de sécurité de l'application.
- `xml` : analyse des réponses XML SRU de la BnF.
- `flutter_zxing` 4.2.0 : lecture locale des codes-barres EAN-13 avec
  le moteur zxing-cpp natif, sans ML Kit ni service Play.

Les tests n'accèdent jamais au réseau.

Les `dependency_overrides` sont réservés à l'application de la règle des
14 jours : ils épinglent uniquement une dépendance transitive dont la
dernière résolution publiée dépasserait le plafond autorisé, jusqu'à sa
date de retrait explicitement datée.
