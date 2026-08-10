#!/usr/bin/env bash
# Sonde de disponibilité pour https://le-bon-plan.com
#
# Elle s'exécute volontairement AILLEURS que sur le serveur du site : une
# surveillance hébergée par ce qu'elle surveille ne peut rien signaler quand
# celui-ci s'arrête.
#
# Trois critères, du plus superficiel au plus utile :
#   1. HTTP 200            — le serveur répond
#   2. le <title> attendu  — c'est bien l'application, pas une page d'erreur d'un
#                            intermédiaire
#   3. au moins un lien /g/ — le catalogue est réellement rendu
#
# Le troisième est le seul qui distingue « l'application tourne » de « l'application
# renvoie une coquille vide » : une page peut répondre 200 avec le bon titre et zéro
# contenu quand la source de données ne répond plus. Une sonde qui ne regarde que le
# code HTTP — ou pire, que le certificat TLS — reste verte pendant ce type de panne.
#
#   ./scripts/sonde.sh
#   URL=https://exemple.test/ ./scripts/sonde.sh     # pour éprouver le chemin d'alerte
#
# Sortie : 0 si tout va bien, 1 si la panne est confirmée après plusieurs tentatives.
set -uo pipefail

URL="${URL:-https://le-bon-plan.com/}"
TITRE_ATTENDU="${TITRE_ATTENDU:-le bon plan}"
TENTATIVES="${TENTATIVES:-3}"
PAUSE="${PAUSE:-20}"
DELAI="${DELAI:-25}"

# Plusieurs tentatives espacées : un échec isolé ne prouve rien (aléa réseau, bascule
# de déploiement de quelques secondes). On ne signale qu'une panne qui dure.
corps=$(mktemp); trap 'rm -f "$corps"' EXIT
echec_final=""

for essai in $(seq 1 "$TENTATIVES"); do
  # Pas de repli `|| echo 000` : curl écrit déjà « 000 » via -w quand la connexion
  # échoue, et le doublon produirait « 000000 », valeur qui ne correspondrait à aucun
  # cas testé plus bas — la sonde afficherait un code illisible au lieu de nommer la
  # panne.
  code=$(curl -s -o "$corps" -w '%{http_code}' --max-time "$DELAI" \
           -H 'User-Agent: sonde-disponibilite/1.0' "$URL" 2>/dev/null)
  [ -z "$code" ] && code="000"

  motif_titre=$(grep -ci "$TITRE_ATTENDU" "$corps" 2>/dev/null || echo 0)
  liens_g=$(grep -oE '/g/[a-z0-9-]{8,}' "$corps" 2>/dev/null | sort -u | wc -l | tr -d ' ')

  if [ "$code" = "200" ] && [ "$motif_titre" -ge 1 ] && [ "$liens_g" -ge 1 ]; then
    echo "OK — essai $essai/$TENTATIVES : HTTP $code, titre présent, $liens_g liens catalogue."
    exit 0
  fi

  if [ "$code" = "000" ];        then raison="aucune réponse (injoignable, DNS ou TLS)"
  elif [ "$code" != "200" ];     then raison="HTTP $code"
  elif [ "$motif_titre" -lt 1 ]; then raison="HTTP 200 mais titre absent"
  else                                raison="HTTP 200 et titre présent, mais aucun contenu de catalogue"
  fi

  echo "échec — essai $essai/$TENTATIVES : $raison"
  echec_final="$raison"
  [ "$essai" -lt "$TENTATIVES" ] && sleep "$PAUSE"
done

echo "PANNE CONFIRMÉE après $TENTATIVES tentatives — $echec_final"
exit 1
