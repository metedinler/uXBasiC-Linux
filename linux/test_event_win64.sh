#!/usr/bin/env bash
# Cross-assemble and execute the two Windows targets from a Linux host.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cases=(r2_call_context/{payload,event_nested,event_payload,event_off,event_pair,slot_alias,slot_direct,slot_disabled,slot_replace,slot_replace_off,slot_replace_same,slot_edges,slot_toggle,slot_toggle_alias,slot_toggle_rebind,slot_if,slot_loop,slot_case,slot_do,slot_else,slot_radix,slot_radix_replace,slot_radix_toggle,slot_independent,slot_independent_replace})
if [[ ${2:-} == --bounds ]]; then
    cases=(wasm_model/array_bounds_param array_bounds/{param_bounds,forward_bounds,static_1d,runtime_bound,redim_bounds,unallocated_dynamic,static_multidim})
elif [[ ${2:-} == --iterators ]]; then
    mapfile -t names < "$root/tests/iterators/expected/array_parity.list"
    cases=("${names[@]/#/iterators/}")
elif [[ ${2:-} == --collections ]]; then
    cases=()
    for file in "$root"/tests/collection_roundtrip/*.uxb; do
        cases+=("collection_roundtrip/$(basename "$file" .uxb)")
    done
fi
runtime=${1:?Supply the folder containing uxb_runtime.dll and libuxb_runtime.a}
runtime=$(cd "$runtime" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cp "$runtime/uxb_runtime.dll" "$work/"
if [[ -f "$runtime/libwinpthread-1.dll" ]]; then cp "$runtime/libwinpthread-1.dll" "$work/"; fi
cd "$work"
for fixture in "${cases[@]}"; do
    suite="$root/tests/${fixture%/*}"
    name=${fixture##*/}
    for mode in ast mir; do
        stem="${mode}_$name"
        artifacts=$(mktemp -d "$work/diagnostics.XXXXXXXX")
        "$root/linux/run_uxb.sh" asm "$suite/$name.uxb" --x64-mode "$mode" --emit-x64-nasm-out "$stem.asm" --out-root "$artifacts"
        rm -rf -- "$artifacts"
        "${NASM:-nasm}" -f win64 "$stem.asm" -o "$stem.obj"
        "${CCWIN:-x86_64-w64-mingw32-gcc}" "$stem.obj" -L"$runtime" -luxb_runtime -o "$stem.exe"
        timeout 30 "${WINE:-wine}" "$work/$stem.exe" | tr -d '\r' > "$stem.out"
        diff -u "$suite/expected/$name.txt" "$stem.out"
        echo "PASS $stem"
    done
done
