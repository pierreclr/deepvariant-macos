#!/bin/bash
# Variables communes a tous les scripts. A sourcer : . "$(dirname "$0")/00_env.sh"
# Tout reste sous $DVROOT : aucun sudo, aucun Homebrew, aucun binaire precompile.
set -euo pipefail
DVROOT="${DVROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SRC="$DVROOT/src"          # sources telechargees
DL="$DVROOT/src/archives"  # archives de sources
PRE="$DVROOT/prefix"       # prefixe d'installation local
LOGS="$DVROOT/logs"
J="${J:-6}"                # parallelisme maximal (la machine fait autre chose)
mkdir -p "$SRC" "$DL" "$PRE/bin" "$PRE/lib" "$PRE/include" "$LOGS"
export PATH="$PRE/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-14.0}"

# dl URL FICHIER SHA256 : telecharge une archive de SOURCES et verifie sa somme.
dl() {
  local url="$1" out="$DL/$2" sha="${3:-}"
  [ -s "$out" ] || curl -sSL -f --retry 3 -o "$out" "$url"
  local got; got=$(shasum -a 256 "$out" | cut -d' ' -f1)
  if [ -n "$sha" ] && [ "$got" != "$sha" ]; then
    echo "SOMME INATTENDUE pour $2 : $got (attendu $sha)" >&2; return 1
  fi
  echo "  $2 sha256=$got"
}
# chrono NOM commande... : execute, journalise, affiche la duree.
chrono() {
  local name="$1"; shift; local t0=$SECONDS
  if "$@" > "$LOGS/$name.log" 2>&1; then echo "  $name : ok ($((SECONDS-t0)) s)"
  else echo "  $name : ECHEC ($((SECONDS-t0)) s), voir $LOGS/$name.log" >&2; tail -25 "$LOGS/$name.log" >&2; return 1; fi
}
