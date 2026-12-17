#!/usr/bin/env bash
# Supply both import libraries, their DLLs and the MinGW runtime dependencies.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
runtime=$(realpath "${1:?directory with uxb_runtime.dll and libuxb_runtime.a}")
big=$(realpath "${2:?directory with uxb_bigfp.dll, libuxb_bigfp.a and dependency DLLs}")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
cp "$big"/*.dll .
cp "$runtime/uxb_runtime.dll" .
"${CCWIN:-x86_64-w64-mingw32-gcc}" -I"$root/runtime_ext/bigfp" \
    "$root/runtime_ext/bigfp/tests/api.c" -L"$big" -luxb_bigfp -o api.exe
timeout 30 "${WINE:-wine}" "$work/api.exe"
for fixture in loop_modes/{entry,short_circuit} big_dispatch/{bigi,bigf,bigd,ball} big_precision/{bigf128,bigf384,bigd28,ball128,mixed} big_lifetime/{counter,snapshot,float_snapshot,nested,while_wend,do_while,do_until,loop_while,loop_until,array_guard}; do
    suite="$root/tests/${fixture%/*}"
    name=${fixture##*/}
    python3 -c 'import sys,json; print(json.load(open(sys.argv[1]))[sys.argv[2]]["output"])' \
        "$suite/cases.json" "$name" > expected.txt
    for mode in ast mir; do
        stem="${name}_$mode"
        "$root/linux/run_uxb.sh" asm "$suite/$name.uxb" --x64-mode "$mode" \
            --emit-x64-nasm-out "$stem.asm" --out-root "$work/$stem"
        if [[ $name == array_guard ]]; then
            if grep -q "call __uxb_rt_big_collect" "$stem.asm"; then
                echo "Unexpected scalar checkpoint in array program" >&2
                exit 1
            fi
        elif [[ $fixture == big_lifetime/* ]]; then
            grep -q "call __uxb_rt_big_collect" "$stem.asm"
        fi
        "${NASM:-nasm}" -f win64 "$stem.asm" -o "$stem.obj"
        "${CCWIN:-x86_64-w64-mingw32-gcc}" "$stem.obj" -L"$runtime" -L"$big" \
            -luxb_runtime -luxb_bigfp -o "$stem.exe"
        timeout 30 "${WINE:-wine}" "$work/$stem.exe" | tr -d '\r' > "$stem.txt"
        diff -u expected.txt "$stem.txt"
        echo "PASS $stem"
    done
done
