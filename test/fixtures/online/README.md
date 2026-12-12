Captures réalisées les 9 et 10 décembre 2026 (UTC), avec le User-Agent
Bookshelf du projet. `openlibrary-isbn.json` est la réponse réelle à l'ISBN
9780747532699 ; `openlibrary-not-found.json` est la réponse réelle vide pour
l'ISBN valide 9791000000008. `openlibrary-search.json` est la recherche réelle
Harry Potter. L'ancienne réponse sans champ ISBN n'est plus utilisée comme
notice : `openlibrary-incomplete.json` est une fixture minimale explicitement
documentée pour couvrir une notice textuelle avec un titre et aucun ISBN.

`bnf-isbn-found.xml` est une réponse réelle de `bib.fuzzyISBN all
"9782070555536"`, contenant une notice dont l'ISBN 010$a
`2-07-055553-4` est normalisé en 9782070555536. `bnf-isbn.xml` est la réponse
réelle sans notice pour `bib.fuzzyISBN all "9791000000008"`.
`bnf-search.xml` est une réponse
réelle de recherche textuelle ; `bnf-incomplete.xml` est une notice minimale
conforme au format UNIMARC, car aucune notice ISBN réelle incomplète n'a été
trouvée.

Les tests lisent ces fichiers locaux et ne font jamais d'accès réseau.
