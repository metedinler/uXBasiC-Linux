#!/usr/bin/env bash
# Exercise real Windows DLL calls in the xtestx fixtures on both x64 paths.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
runtime=$(cd "${1:?Supply the MinGW import library and runtime DLL directory}" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cp "$runtime/uxb_runtime.dll" "$work/"
cd "$work"
uxb="$root/linux/run_uxb.sh"
cc=${CCWIN:-x86_64-w64-mingw32-gcc}
for fixture in adim08/positive/adim08_call_dll adim15/positive/adim15_call_dll_beep \
               adim36_full_surface/positive/32_winapi_messagebox_decl s780_dll_sifir_arguman; do
    source_file="$root/xtestx/$fixture.bas"
    name=${fixture##*/}
    : >expected.txt
    if [[ $name == s780_dll_sifir_arguman ]]; then
        source_file="$root/tests/kv_kapanis/$name.uxb"
        awk '{sub(/\r$/,"");print}' "$root/tests/kv_kapanis/expected/$name.txt" >expected.txt
    elif [[ $name == 32_winapi_messagebox_decl ]]; then
        echo WINAPI_ROUTE >expected.txt
    fi
    "$uxb" ffi "$source_file" -o "$work/$name"
    resolver=$(find "$name" -name ffi_resolver.c -type f)
    test -f "$resolver"
    "${NASM:-nasm}" -f win64 "${resolver%/*}/ffi_call_x64_stubs.asm" -o "$name.obj"
    for mode in ast mir; do
        stem="${mode}_$name"
        "$uxb" asm "$source_file" --x64-mode "$mode" --emit-x64-nasm-out "$stem.asm"
        "${NASM:-nasm}" -f win64 "$stem.asm" -o "$stem.obj"
        # AST emits its own stubs. MIR references the separate FFI object.
        objects=("$stem.obj")
        if [[ $mode == mir ]]; then objects+=("$name.obj"); fi
        "$cc" "${objects[@]}" "$resolver" -L"$runtime" -luxb_runtime -o "$stem.exe"
        timeout 30 "${WINE:-wine}" "$work/$stem.exe" | tr -d '\r' > "$stem.out"
        diff -u expected.txt "$stem.out"
        echo "PASS $stem"
    done
done
