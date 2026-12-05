# ADR 0003 : modèle de données

- **Statut :** accepté
- **Date :** 2026-12-05

## Décisions

- **Œuvre, édition et exemplaire sont trois entités distinctes.** Une œuvre
  représente le contenu indépendamment de ses publications, une édition porte
  les données bibliographiques et un exemplaire représente ce qui est possédé
  ou emprunté. Cette séparation permet de décrire plusieurs éditions et
  exemplaires d'une même œuvre.
- **La note est portée par une lecture.** Une œuvre peut être relue et chaque
  lecture peut ainsi avoir sa propre note, son état et ses dates.
- **Les collections regroupent des œuvres.** Elles restent indépendantes des
  éditions et des exemplaires, car elles classent le contenu plutôt que les
  copies physiques.
- **Les statistiques sont calculées à la demande.** Elles sont dérivables des
  lectures et des exemplaires ; ne pas les stocker évite les données redondantes
  et incohérentes.
- **Chaque ligne reçoit un UUID v4.** Les identifiants texte sont créés côté
  client pour être uniques sans dépendre d'un compteur centralisé.
- **La suppression est douce.** `deleted_at` conserve les lignes et leur
  historique ; aucune relation ne supprime ses dépendances en cascade.
- **Les dates sont stockées en UTC.** Cela donne une référence temporelle unique
  et évite les ambiguïtés liées aux fuseaux horaires.
