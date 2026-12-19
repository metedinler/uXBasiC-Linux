#!/usr/bin/env bash
# Cross-assemble and execute the two Windows targets from a Linux host.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cases=(r2_call_context/{payload,event_nested,event_payload,event_off,event_pair,slot_alias,slot_direct,slot_disabled,slot_replace,slot_replace_off,slot_replace_same,slot_edges,slot_toggle,slot_toggle_alias,slot_toggle_rebind,slot_if,slot_loop,slot_case,slot_do,slot_else,slot_radix,slot_radix_replace,slot_radix_toggle,slot_independent,slot_independent_replace})
modes=(ast mir)
if [[ ${2:-} == --bounds ]]; then
    cases=(wasm_model/array_bounds_param array_bounds/{param_bounds,forward_bounds,static_1d,runtime_bound,redim_bounds,unallocated_dynamic,static_multidim})
elif [[ ${2:-} == --iterator-lifetime ]]; then
    cases=(iterators/dynamic_each_{return,exit,throw,nested,call_throw,finally_throw,relay} iterators/{managed_record_each,dynamic_managed_record,managed_record_exit,static_managed_record})
elif [[ ${2:-} == --iterator-bounds ]]; then
    cases=(iterators/{record_array_bounds,record_grid_bounds,inline_grid_bounds,inline_ref_bounds,inline_ref_shift_bounds,inline_ref_multi_bounds})
elif [[ ${2:-} == --ref-generation ]]; then
    modes=(ast mir)
    cases=(r2_ptr_ref/ref_{param_bad,param_live,choice,two_bad,other_live,fresh,owner_copy,managed_string_alias_copy,redim_bad,stale_write,erase_bad})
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
    for mode in "${modes[@]}"; do
        stem="${mode}_$name"
        artifacts=$(mktemp -d "$work/diagnostics.XXXXXXXX")
        "$root/linux/run_uxb.sh" asm "$suite/$name.uxb" --x64-mode "$mode" --emit-x64-nasm-out "$stem.asm" --out-root "$artifacts"
        rm -rf -- "$artifacts"
        "${NASM:-nasm}" -f win64 "$stem.asm" -o "$stem.obj"
        "${CCWIN:-x86_64-w64-mingw32-gcc}" "$stem.obj" -L"$runtime" -luxb_runtime -o "$stem.exe"
        if [[ ${2:-} == --iterator-bounds || ( ${2:-} == --ref-generation && ( $name == *_bad || $name == ref_stale_write ) ) ]]; then
            rc=0
            timeout 30 "${WINE:-wine}" "$work/$stem.exe" >"$stem.out" 2>&1 || rc=$?
            test "$rc" = 1
            if [[ ${2:-} == --ref-generation ]]; then
                grep -qi "invalid or expired REF generation" "$stem.out"
            else
                grep -qi "index out of bounds" "$stem.out"
            fi
            if grep -q 777 "$stem.out"; then exit 1; fi
            echo "PASS $stem"
            continue
        fi
        if [[ ${2:-} == --iterator-lifetime ]]; then
            timeout 30 "${WINE:-wine}" "$work/$stem.exe" >"$stem.raw" 2>"$stem.trace"
            tr -d '\r' <"$stem.raw" >"$stem.out"
            tr -d '\r' <"$stem.trace" | awk '
                /^ITER_OPEN / { if ($2 in live) bad=1; live[$2]=1; opened++; count++; if ($3 != count) bad=1 }
                /^ITER_CLOSE / { if (!($2 in live)) bad=1; delete live[$2]; count--; if ($3 != count) bad=1 }
                END { print "opened", opened+0, "remaining", count+0; exit (bad || !opened || count != 0) }
            '
        else
            timeout 30 "${WINE:-wine}" "$work/$stem.exe" | tr -d '\r' > "$stem.out"
        fi
        diff -u "$suite/expected/$name.txt" "$stem.out"
        echo "PASS $stem"
    done
done
