#!/bin/bash
# Compile depuis les sources, dans $PRE, toutes les dependances natives que le
# portage attend normalement de Homebrew : xz (liblzma), libdeflate, htslib 1.18,
# abseil, protobuf (+ protoc), re2, en-tetes boost ; pre-telecharge libssw et
# googletest (que CMake irait sinon chercher lui-meme par FetchContent).
. "$(dirname "$0")/00_env.sh"
CM="$PRE/bin/cmake"
CMF=(-DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PRE" -DCMAKE_PREFIX_PATH="$PRE"
     -DBUILD_SHARED_LIBS=OFF -DCMAKE_CXX_STANDARD=17 -DCMAKE_POSITION_INDEPENDENT_CODE=ON
     -DCMAKE_OSX_ARCHITECTURES=arm64 -DBUILD_TESTING=OFF)

echo "== archives de sources (sommes SHA-256 relevees au premier telechargement, le 04/12/2026)"
dl https://github.com/tukaani-project/xz/releases/download/v5.6.3/xz-5.6.3.tar.gz xz-5.6.3.tar.gz b1d45295d3f71f25a4c9101bd7c8d16cb56348bbef3bbc738da0351e17c73317
dl https://github.com/ebiggers/libdeflate/archive/refs/tags/v1.22.tar.gz libdeflate-1.22.tar.gz 7f343c7bf2ba46e774d8a632bf073235e1fd27723ef0a12a90f8947b7fe851d6
dl https://github.com/samtools/htslib/releases/download/1.18/htslib-1.18.tar.bz2 htslib-1.18.tar.bz2 f1ab53a593a2320a1bfadf4ef915dae784006c5b5c922c8a8174d7530a9af18f
dl https://github.com/abseil/abseil-cpp/archive/refs/tags/20260107.1.tar.gz abseil-20260107.1.tar.gz 4314e2a7cbac89cac25a2f2322870f343d81579756ceff7f431803c2c9090195
dl https://github.com/protocolbuffers/protobuf/releases/download/v34.1/protobuf-34.1.tar.gz protobuf-34.1.tar.gz e4e6ff10760cf747a2decd1867741f561b216bd60cc4038c87564713a6da1848
dl https://github.com/google/re2/archive/refs/tags/2025-11-05.tar.gz re2-2025-11-05.tar.gz 87f6029d2f6de8aa023654240a03ada90e876ce9a4676e258dd01ea4c26ffd67
dl https://archives.boost.io/release/1.86.0/source/boost_1_86_0.tar.gz boost_1_86_0.tar.gz 2575e74ffc3ef1cd0babac2c1ee8bdb5782a0ee672b1912da40e5b4b591ca01f
dl https://github.com/mengyao/Complete-Striped-Smith-Waterman-Library/archive/v1.2.5.tar.gz libssw-1.2.5.tar.gz b294c0cb6f0f3d578db11b4112a88b20583b9d4190b0a9cf04d83bb6a8704d9a
dl https://github.com/google/googletest/archive/refs/tags/v1.14.0.tar.gz googletest-1.14.0.tar.gz 8ad598c73ad796e0d8280b082cebd82a630d73e73cd3c70057938a6501bba5d7

cd "$SRC"
if [ ! -f "$PRE/lib/liblzma.a" ]; then
  rm -rf xz-5.6.3; tar xzf "$DL/xz-5.6.3.tar.gz"
  chrono xz bash -c "cd xz-5.6.3 && ./configure --prefix='$PRE' --disable-shared --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo --disable-scripts --disable-doc --disable-nls && make -j$J && make install"
fi
if [ ! -f "$PRE/lib/libdeflate.a" ]; then
  rm -rf libdeflate-1.22; tar xzf "$DL/libdeflate-1.22.tar.gz"
  chrono libdeflate bash -c "cd libdeflate-1.22 && mkdir -p o && for f in lib/*.c lib/arm/*.c; do clang -O2 -I. -c \$f -o o/\$(basename \$f .c).o || exit 1; done && ar rcs '$PRE/lib/libdeflate.a' o/*.o && cp libdeflate.h '$PRE/include/'"
fi
if [ ! -f "$PRE/lib/libhts.a" ]; then
  rm -rf htslib-1.18; tar xjf "$DL/htslib-1.18.tar.bz2"
  # libcurl desactive : pas d'acces gs:// / s3:// / https depuis htslib (fichiers locaux seulement).
  chrono htslib bash -c "cd htslib-1.18 && ./configure --prefix='$PRE' --disable-libcurl --disable-s3 --disable-gcs --with-libdeflate CPPFLAGS='-I$PRE/include' LDFLAGS='-L$PRE/lib' && make -j$J && make install"
fi
if [ ! -f "$PRE/lib/libabsl_base.a" ]; then
  rm -rf abseil-cpp-20260107.1; tar xzf "$DL/abseil-20260107.1.tar.gz"
  chrono abseil bash -c "'$CM' -S abseil-cpp-20260107.1 -B abseil-cpp-20260107.1/_b ${CMF[*]} -DABSL_PROPAGATE_CXX_STD=ON -DABSL_BUILD_TESTING=OFF -DABSL_ENABLE_INSTALL=ON && '$CM' --build abseil-cpp-20260107.1/_b -j$J && '$CM' --install abseil-cpp-20260107.1/_b"
fi
if [ ! -x "$PRE/bin/protoc" ]; then
  rm -rf protobuf-34.1; tar xzf "$DL/protobuf-34.1.tar.gz"
  chrono protobuf bash -c "'$CM' -S protobuf-34.1 -B protobuf-34.1/_b ${CMF[*]} -Dprotobuf_BUILD_TESTS=OFF -Dprotobuf_ABSL_PROVIDER=package -Dprotobuf_BUILD_SHARED_LIBS=OFF && '$CM' --build protobuf-34.1/_b -j$J && '$CM' --install protobuf-34.1/_b"
fi
if [ ! -f "$PRE/lib/libre2.a" ]; then
  rm -rf re2-2025-11-05; tar xzf "$DL/re2-2025-11-05.tar.gz"
  chrono re2 bash -c "'$CM' -S re2-2025-11-05 -B re2-2025-11-05/_b ${CMF[*]} -DRE2_BUILD_TESTING=OFF && '$CM' --build re2-2025-11-05/_b -j$J && '$CM' --install re2-2025-11-05/_b"
fi
if [ ! -d "$PRE/include/boost" ]; then
  # En-tetes seulement (boost.graph pour le graphe de De Bruijn du realigneur) : rien a compiler.
  chrono boost-headers tar xzf "$DL/boost_1_86_0.tar.gz" -C "$PRE/include" --strip-components 1 boost_1_86_0/boost
fi
for p in libssw-1.2.5:Complete-Striped-Smith-Waterman-Library-1.2.5 googletest-1.14.0:googletest-1.14.0; do
  a="${p%%:*}"; d="${p##*:}"
  [ -d "$SRC/$d" ] || tar xzf "$DL/$a.tar.gz" -C "$SRC"
done
ls "$PRE/lib" | tr '\n' ' '; echo; "$PRE/bin/protoc" --version
