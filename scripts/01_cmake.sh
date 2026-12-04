#!/bin/bash
# Compile CMake depuis ses sources (aucun CMake ni Homebrew sur la machine).
# Le portage exige CMake >= 3.27.
. "$(dirname "$0")/00_env.sh"
V=3.31.6
[ -x "$PRE/bin/cmake" ] && { "$PRE/bin/cmake" --version | head -1; exit 0; }
echo "== cmake $V (sources)"
dl "https://github.com/Kitware/CMake/releases/download/v$V/cmake-$V.tar.gz" "cmake-$V.tar.gz" 653427f0f5014750aafff22727fb2aa60c6c732ca91808cfb78ce22ddd9e55f0
[ -d "$SRC/cmake-$V" ] || tar xzf "$DL/cmake-$V.tar.gz" -C "$SRC"
cd "$SRC/cmake-$V"
# Reprise possible : le bootstrap n'est refait que s'il n'a pas abouti.
[ -x Bootstrap.cmk/cmake ] && [ -f Makefile ] || chrono cmake-bootstrap ./bootstrap --prefix="$PRE" --parallel="$J" -- -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF
chrono cmake-make make -j"$J"
chrono cmake-install make install
"$PRE/bin/cmake" --version | head -1
