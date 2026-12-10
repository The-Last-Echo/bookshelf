Captures réalisées le 2026-12-09 (UTC). Les fichiers
openlibrary-isbn.json, openlibrary-search.json, openlibrary-not-found.json et
openlibrary-incomplete.json sont des réponses des services réels. La réponse
Open Library par ISBN inconnu renvoie une notice sans rapport ; le fixture
incomplet conserve cette réponse réelle. Le fixture introuvable vient d'une
recherche texte unique sans résultat.

Les réponses BnF ISBN, recherche et introuvable sont des réponses réelles.
Trois requêtes ISBN SRU ont renvoyé le diagnostic 1/10 ; la recherche texte a
renvoyé des notices. bnf-incomplete.xml est une notice minimale fidèle au
format UNIMARC documenté, car aucune notice réelle ISBN incomplète n'a pu être
récupérée dans ces requêtes.

Les tests lisent ces fichiers locaux et ne font jamais d'accès réseau.
