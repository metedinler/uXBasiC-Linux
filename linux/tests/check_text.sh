#!/usr/bin/env bash
# Check native text ownership and ensure web targets still reject native services.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
uxb="$root/linux/run_uxb.sh"
cat >sanitize <<'CC'
#!/usr/bin/env bash
exec gcc -g -fsanitize=address,undefined -fno-omit-frame-pointer "$@" -no-pie
CC
chmod +x sanitize
suite="$root/tests/elf_text"
for src in "$suite"/*.uxb; do
    name=$(basename "$src" .uxb)
    python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))[sys.argv[2]]["output"])' "$suite/cases.json" "$name" >expected
    CC="$work/sanitize" "$uxb" elf64 "$src" -o program
    ASAN_OPTIONS=detect_leaks=1 UBSAN_OPTIONS=halt_on_error=1 timeout 15 ./program >actual
    diff -u expected actual
    echo "PASS sanitized $name"
done
cat >dll_only.uxb <<'UXB'
PRINT CALL(DLL, "ucrtbase.dll", "strlen", U64, "STRPTR", "uXBasic")
UXB
for src in "$work/dll_only.uxb" "$root/tests/compiler_consolidation/ffi_optional_metadata.uxb" "$root/tests/r2_ptr_ref/typed_ptr_memory.uxb"; do
    if "$uxb" jsw "$src" --js-out check.js >log 2>&1; then exit 1; fi
    grep -q NATIVE_ONLY_UNSUPPORTED_ON_JS log || { cat log; exit 1; }
    if "$uxb" wat "$src" --wat-out check.wat >log 2>&1; then exit 1; fi
    grep -q NATIVE_ONLY_UNSUPPORTED_ON_WASM log || { cat log; exit 1; }
    echo "PASS JS and WAT rejected $(basename "$src")"
done
