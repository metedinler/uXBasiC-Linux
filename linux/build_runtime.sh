#!/usr/bin/env bash
# Build the same C ABI used by the Windows slot/task runtime.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
src="$here/../native/uxb_runtime"
out=${1:-"$here/out/lib"}
mkdir -p "$out"
work=$(mktemp -d "$out/.runtime.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
compiler=("${CXX:-g++}" -std=c++17 -O2 -pthread)
"${compiler[@]}" -shared -fPIC -Wl,-z,defs -Wl,-soname,libuxb_runtime.so \
    "$src"/*.cpp "$src"/backends/*.cpp -o "$work/libuxb_runtime.so"
for name in runtime_smoke slot_rebind; do
    "${compiler[@]}" "$src/tests/$name.cpp" -L"$work" -luxb_runtime \
        -Wl,-rpath,'$ORIGIN' -o "$work/$name"
    LD_LIBRARY_PATH="$work${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$work/$name"
done
"${compiler[@]}" -UNDEBUG "$src/tests/runtime_values.cpp" -L"$work" -luxb_runtime \
    -Wl,-rpath,'$ORIGIN' -o "$work/runtime_values"
python3 "$here/check_runtime_values.py" "$work/runtime_values"
mv -f "$work/runtime_calls.json" "$out/runtime_calls.json"
mv -f "$work/libuxb_runtime.so" "$out/libuxb_runtime.so"
