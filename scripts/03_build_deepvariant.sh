#!/bin/bash
# Recupere les sources (DeepVariant v1.10.0 officiel + portage natif Apple silicon
# du PR google/deepvariant#1085, commit fige) et compile le binaire « deepvariant ».
# Aucune modification des sources du portage : Homebrew est remplace par le faux
# « brew » de scripts/shim, et FetchContent par des sources deja telechargees.
. "$(dirname "$0")/00_env.sh"
PR_SHA=9dc2a16078c6870baec693ea2d7a4fe9fc950037   # tete du PR #1085 (15/07/2026)
UP="$SRC/deepvariant"; PORT="$SRC/deepvariant-pr1085"; B="$DVROOT/build"
if [ ! -d "$PORT" ]; then
  echo "== sources (clone superficiel : le depot complet depasse 1 Go)"
  mkdir -p "$UP" && cd "$UP" && git init -q && git remote add origin https://github.com/google/deepvariant.git
  git fetch -q --depth 1 origin refs/tags/v1.10.0:refs/tags/v1.10.0 refs/pull/1085/head:refs/heads/pr1085
  git checkout -q v1.10.0 && git worktree add -q "$PORT" pr1085
fi
[ "$(git -C "$PORT" rev-parse HEAD)" = "$PR_SHA" ] || { echo "commit du portage inattendu" >&2; exit 1; }
for p in "$DVROOT"/patches/*.patch; do
  [ -e "$p" ] || continue
  git -C "$PORT" apply --check "$p" 2>/dev/null && git -C "$PORT" apply "$p" && echo "  correctif applique : $(basename "$p")"
done
export DV_DEPS_PREFIX="$PRE"
# protobuf est ici une bibliotheque STATIQUE (partagee chez Homebrew). Sans
# CMAKE_FIND_PACKAGE_PREFER_CONFIG, find_package(protobuf) prend le module FindProtobuf de CMake,
# qui ignore les dependances de libprotobuf.a (utf8_range, abseil) : symboles manquants a l'edition de liens.
echo "== configuration"
chrono dv-configure "$PRE/bin/cmake" -S "$PORT" -B "$B" -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release \
  -DBREW_EXECUTABLE="$DVROOT/scripts/shim/brew" \
  -DCMAKE_PREFIX_PATH="$PRE" -DCMAKE_LIBRARY_PATH="$PRE/lib" \
  -DCMAKE_EXE_LINKER_FLAGS="-L$PRE/lib" -DCMAKE_FIND_PACKAGE_PREFER_CONFIG=ON \
  -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
  -DFETCHCONTENT_SOURCE_DIR_LIBSSW="$SRC/Complete-Striped-Smith-Waterman-Library-1.2.5" \
  -DFETCHCONTENT_SOURCE_DIR_GOOGLETEST="$SRC/googletest-1.14.0"
echo "== compilation (-j$J)"
chrono dv-build "$PRE/bin/cmake" --build "$B" --target "${DV_TARGET:-deepvariant}" -j"$J"
ls -la "$B/bin/deepvariant"; file "$B/bin/deepvariant"; otool -L "$B/bin/deepvariant"
