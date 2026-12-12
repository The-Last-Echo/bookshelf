# ADR 0020 : recherche de métadonnées en ligne

- **Statut :** accepté
- **Date :** 2026-12-09

## Décisions

- La recherche en ligne est facultative et ne s'exécute qu'à la suite d'un
  appel explicite. Aucun écran ni déclenchement automatique n'est ajouté ici.
  Une absence de résultat ou un échec réseau ne bloque pas la saisie manuelle.
- Le domaine reste indépendant de Flutter et Drift. Les sources sont isolées
  derrière MetadataSource ; le transport utilise dart:io derrière HttpFetcher.
  Les réponses ne sont pas écrites dans la bibliothèque.
- La politique générale et chaque préférence sont consultées via
  OnlineAccessPolicy.canUse avant l'attente de débit et avant chaque requête.
  Une source désactivée lève OnlineAccessDisabled. Pour les ISBN commençant
  par 978-2 ou 979-10, la BnF est prioritaire ; Open Library l'est sinon.
  L'autre source complète les champs absents. Chaque notice conserve tous
  ses ISBN normalisés en ISBN-13 ; une notice n'est retournée que si elle
  porte l'ISBN demandé. Une notice sans ISBN ou portant seulement d'autres
  ISBN est traitée comme introuvable, sans erreur. La BnF recherche par
  `bib.fuzzyISBN all "<ISBN-13>"` (guillemets requis), et vérifie aussi
  l'EAN 073$a après validation du préfixe 978/979 et de la clé. Pour le texte,
  Open Library est appelée en premier, les résultats sont dédoublonnés par
  ISBN-13 et plafonnés à 20 ; les erreurs partielles restent dans le résultat.
- Le cache de résultats est limité à 50 entrées et à la durée de vie du service
  en mémoire. Aucun cache persistant, module téléchargeable, écran, migration
  ou changement de schéma n'est ajouté.
- Chaque requête est limitée à 10 secondes et à 2 Mio. Il n'y a pas de relance
  automatique. Un limiteur partagé impose au moins 1,1 seconde entre deux
  demandes d'un même hôte. Les requêtes n'envoient que l'ISBN ou le texte
  demandé, jamais de donnée de bibliothèque.
- Le transport HTTPS refuse les redirections vers un hôte qui n'est pas
  explicitement autorisé pour la source. Il n'ajoute pas de cookies. L'agent
  utilisateur est
  Bookshelf/<version> (+https://github.com/the-last-echo/bookshelf), avec la
  version provenant de lib/core/app_info.dart.

## Dépendance xml

Le registre pub.dev a été consulté le 9 décembre 2026. La dernière version
stable était 7.2.0, publiée le 4 décembre 2026 : moins de 14 jours, elle
n'est donc pas retenue. La version stable 7.1.0, publiée le 27 septembre
2026, est épinglée directement ; elle satisfait l'environnement Dart du projet.
Le fichier LICENSE de la version résolue xml-7.1.0 a été lu dans le cache
pub : licence MIT, compatible avec GPL-3.0. Le dépôt public
[renggli/dart-xml](https://github.com/renggli/dart-xml) était actif ; son
dernier commit vérifié était b68919984df2a6422160320d66a76f4c376b963c,
daté du 5 décembre 2026. L'arbre flutter pub deps ne contenait ni Firebase
ni Google Play Services.

## Open Library

Documentation officielle consultée :

- [API générale](https://openlibrary.org/developers/api) : search.json,
  recherche par ISBN ou texte, réponses JSON. La documentation demande un
  agent utilisateur identifié, recommande de mettre les réponses en cache,
  déconseille le moissonnage et annonce une limite par défaut de 1 requête/s.
- [Covers API](https://openlibrary.org/dev/docs/api/covers) : URL par ISBN,
  identifiant Open Library ou identifiant de couverture ; tailles S/M/L.
  L'URL ?default=false renvoie une 404 si la couverture est absente.
  L'API déconseille le crawling ; pour les accès par ISBN elle indique une
  limite de 100 demandes par IP sur 5 minutes. Un lien de courtoisie vers
  Open Library est apprécié. L'application conserve l'URL distante et ne
  télécharge pas la couverture dans la bibliothèque.
- La page officielle [Licensing](https://openlibrary.org/developers/licensing)
  ne permet pas de confirmer une licence globale applicable à toutes les
  données agrégées et aux images ; l'application attribue Open Library comme
  source et n'affirme pas de licence uniforme pour ces contenus.

La cause du faux positif Open Library était double : `/search.json?isbn=...`
peut renvoyer des documents sans inclure le champ `isbn` par défaut (la
réponse précédente avait `q` vide et aucun ISBN) et l'adaptateur attribuait
artificiellement l'ISBN demandé à toute notice reçue. Le service de fusion
acceptait ensuite le premier résultat sans contrôle. Le paramètre `isbn` est
bien documenté par l'API de recherche ; l'application demande désormais
explicitement `fields=isbn,...`, normalise tous les ISBN de la notice et
contrôle la correspondance dans l'adaptateur et dans le domaine. Les réponses
capturées sont `openlibrary-isbn.json` (9780747532699 trouvé) et
`openlibrary-not-found.json` (ISBN valide 9791000000008, zéro résultat).
`openlibrary-incomplete.json` est volontairement une fixture minimale : une
notice avec titre et liste ISBN vide, utilisée pour tester un résultat
incomplet de recherche texte et son rejet en recherche ISBN.

## BnF

Documentation officielle consultée : [API SRU du Catalogue général](https://catalogue.bnf.fr/api/SRU)
et [documentation des API BnF](https://api.bnf.fr/fr). Des requêtes réelles
`bib.fuzzyISBN all "9782070555536"`, `... "9782070408504"` et
`... "9782070360024"` renvoient chacune une notice. Les essais du 20 bis
omettaient les guillemets. `bib.isbn all "2-07-055553-4"` renvoie également
une notice, tandis que `bib.isbn all "9782070408504"` n'en renvoie pas.

La fixture `bnf-isbn-found.xml` capture la réponse réelle trouvée par
`bib.fuzzyISBN all "9782070555536"` et `bnf-isbn.xml` la réponse réelle sans
notice pour `9791000000008`.

- Le schéma `unimarcXchange` est conservé. Le parseur lit le titre (200), les
  auteurs (700/701/702 ou 200$f/g), éditeur/date (210/214), étendue (215),
  langue (101), tous les ISBN (010$a et EAN 073$a), résumé (330/327) et sujets (606/610).
- Les conditions officielles de réutilisation des couvertures BnF n'ont pas
  pu être établies avec certitude ; aucune URL de couverture BnF n'est produite.
  Les métadonnées sont attribuées à la BnF sous Licence Ouverte.

## Confidentialité et exploitation

Les appels ne transmettent que la requête explicite de la personne. Il n'y a
ni identifiant de compte, cookie, adresse électronique, données de
bibliothèque, synchronisation ou téléchargement de module. Seuls
openlibrary.org et catalogue.bnf.fr sont des hôtes de requête ; les
couvertures Open Library utilisent covers.openlibrary.org comme URL distante,
sans redirection HTTP demandée par cette fonctionnalité.

Le vérificateur de contrat réseau n'est pas exécuté en CI et utilise le réseau :

    dart run tool/check_sources.dart

Il vérifie l'ISBN 9782070555536 (ou l'ISBN facultatif passé en argument) par
recherche ISBN dans les deux sources et contrôle la présence du même ISBN. Il
affiche OK/ÉCHEC par source et quitte avec le code 1 si un contrôle échoue.
Tous les tests du dépôt utilisent des fixtures locales et n'accèdent jamais
au réseau.
