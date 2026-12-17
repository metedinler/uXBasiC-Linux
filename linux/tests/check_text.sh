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
CC="$work/sanitize" "$uxb" elf64 "$root/tests/native_nul/fields.uxb" -o program
ASAN_OPTIONS=detect_leaks=1 UBSAN_OPTIONS=halt_on_error=1 timeout 15 ./program >actual
python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["fields"]["output"])' "$root/tests/native_nul/cases.json" >expected
diff -u expected actual
echo "PASS sanitized native_nul/fields"
cat >binary.uxb <<'UXB'
DIM msg AS STRING = "A" + CHR(0) + "B"
PRINT msg
UXB
printf 'A\0B\n' >expected
CC="$work/sanitize" "$uxb" elf64 binary.uxb -o binary
timeout 15 ./binary >actual
cmp expected actual
echo "PASS PRINT 41 00 42 0a"
CC="$work/sanitize" "$uxb" elf64 "$root/tests/native_nul/print_bytes.uxb" -o print_bytes
python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["print_bytes"]["output"])' "$root/tests/native_nul/cases.json" >expected
timeout 15 ./print_bytes >actual
cmp expected actual
echo "PASS native_nul/print_bytes"
CC="$work/sanitize" "$uxb" elf64 "$root/linux/tests/text_stress.uxb" -o stress
printf '2049\n2050\n90\n0\n' >expected
ASAN_OPTIONS=detect_leaks=1 UBSAN_OPTIONS=halt_on_error=1 timeout 20 ./stress >actual
cmp expected actual
echo "PASS 2048 BYREF calls with embedded NUL bytes"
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

# A subsequent allocation must not revive an alias left behind by DELETE.
cat >stale.uxb <<'UXB'
CLASS TextHolder
 PUBLIC
 value AS STRING
END CLASS
DIM boxA AS TextHolder = NEW TextHolder()
boxA.value = "old"
DIM boxB AS TextHolder = boxA
DELETE boxA
DIM boxC AS TextHolder = NEW TextHolder()
boxC.value = "new"
PRINT boxB.value
UXB
CC="$work/sanitize" "$uxb" elf64 stale.uxb -o stale
if ASAN_OPTIONS=detect_leaks=1 UBSAN_OPTIONS=halt_on_error=1 timeout 15 ./stale >actual 2>error; then
    exit 1
fi
test ! -s actual
printf 'field access on a null object reference\n' >expected
diff -u expected error
for mode in AST MIR; do
    if "$uxb" run stale.uxb --interpreter-backend "$mode" >actual 2>&1; then
        exit 1
    fi
    grep -q 'field access on a null object reference' actual
done
echo "PASS rejected deleted alias after allocation"

cat >object_loop.uxb <<'UXB'
CLASS PairText
 PUBLIC
 firstText AS STRING
 secondText AS STRING
 CONSTRUCTOR(a AS STRING, b AS STRING)
  THIS.firstText = a
  THIS.secondText = b
 END CONSTRUCTOR
 METHOD Joined(suffix AS STRING) AS STRING
  RETURN THIS.firstText + THIS.secondText + suffix
 END METHOD
END CLASS
DIM idx AS I32
DIM total AS I32 = 0
DIM box AS PairText
FOR idx = 1 TO 2048
 box = NEW PairText("A" + CHR(0), "B")
 total = total + LEN(box.Joined("!"))
 DELETE box
NEXT idx
PRINT total
UXB
CC="$work/sanitize" "$uxb" elf64 object_loop.uxb -o object_loop
ASAN_OPTIONS=detect_leaks=1 UBSAN_OPTIONS=halt_on_error=1 timeout 15 ./object_loop >actual
printf '8192\n' >expected
diff -u expected actual
echo "PASS 2048 object allocations, method returns and deletions"
