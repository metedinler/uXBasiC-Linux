#!/usr/bin/env bash
# GCC, G++, libquadmath, libpcre2-dev, libzstd-dev, libffi-dev, libmpfr-dev, libgmp-dev, libglib2.0-dev, pkg-config, Python 3
set -Eeuo pipefail
here=$(cd "$(dirname "$0")" && pwd)
src="$here/../runtime_ext"
out=${1:-"$here/out/lib"}
mkdir -p "$out"
exec 3>&2 2>>"$out/build.log"
trap 'echo "Kitaplık doğrulaması başarısız. Günlük: $out/build.log" | tee -a "$out/build.log" >&3 || true' ERR
build() {
    local name=$1 file=$2
    shift 2
    "${CC:-gcc}" -O2 -fPIC -shared -Wl,-z,defs -Wl,-soname,"lib$name.so" \
        "$src/$file.c" "$@" -lm -o "$out/lib$name.so"
}
for name in uxaimath uxdataset uxmath uxmathcore uxnn uxnn2 uxnn3 uxstats uxstats2; do
    build "$name" "$name/$name"
done
build uxtensor uxtensor/uxtensor -DUXTENSOR_NO_OPENBLAS
build uxffi uxffi/uxffi -D_GNU_SOURCE -lffi -ldl -pthread
build uxb_bigfp bigfp/uxb_bigfp_mpfr -DUXB_HAVE_GMP "$src/bigfp/uxb_bigi_gmp.c" "$src/bigfp/uxb_biginit_bridge_adim44.c" -lmpfr -lgmp
"${CC:-gcc}" -std=c11 -Wall -Werror -UNDEBUG -I"$src/bigfp" "$src/bigfp/tests/api.c" \
    -L"$out" -luxb_bigfp -Wl,-rpath,'$ORIGIN' -o "$out/bigfp_api"
"$out/bigfp_api"
"${CC:-gcc}" -std=c11 -Wall -Werror -UNDEBUG -pthread -I"$src/bigfp" "$src/bigfp/tests/native_threads.c" \
    -L"$out" -luxb_bigfp -Wl,-rpath,'$ORIGIN' -o "$out/bigfp_threads"
"$out/bigfp_threads"
python3 "$src/bigfp/tests/intervals.py" "$out/libuxb_bigfp.so"
glib_flags=${UXB_GLIB_FLAGS:-$(pkg-config --cflags --libs glib-2.0)}
read -r -a glib_args <<< "$glib_flags"
build uxcollections uxcollections/uxcollections_glib -include "$src/uxcollections/uxcollections.h" "${glib_args[@]}" -ldl -Wl,-rpath,'$ORIGIN'
"${CC:-gcc}" -std=c11 -Wall -Werror "$here/../tests/uxcollections/uxcollections_dll_probe.c" \
    -L"$out" -luxcollections -lm -Wl,-rpath,'$ORIGIN' -o "$out/uxcollections_probe"
"$out/uxcollections_probe"
build uxgraph uxgraph/uxgraph_igraph
build uxmatrix uxmatrix/uxmatrix_openblas
build uxb_fp80 fp80/uxb_fp80_ld -lquadmath
build uxb_fp128 fp128/uxb_fp128_quad -lquadmath
build uxregex uxregex/uxregex -lpcre2-8
build uxcompress uxcompress/uxcompress -lzstd
cxx=("${CXX:-g++}" -O2 -std=c++17 -I"$src/uxclz/include")
"${cxx[@]}" -fPIC -shared -Wl,-z,defs -DUXCLZ_BUILD_DLL "$src/uxclz/src/uxclz.cpp" -o "$out/libuxclz.so"
"${cxx[@]}" "$src/uxclz/tests/uxclz_smoke.cpp" -L"$out" -luxclz -Wl,-rpath,'$ORIGIN' -o "$out/uxclz_smoke"
"$out/uxclz_smoke"
"$here/build_runtime.sh" "$out"
python3 "$here/check_libraries.py" "$out" "$out/checked_calls.json"
python3 "$here/check_library_exports.py" "$out"
