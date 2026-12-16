#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
exec 3>&2 2>>"$root/out/elf-test.log"
trap 'echo "ELF64 testi başarısız. Günlük $root/out/elf-test.log" >&3' ERR
check() {
    local src="${3:-$root/tests/$1.uxb}"
    printf '%s\n' "$2" >expected
    "$root/run_uxb.sh" elf64 "$src" -o "$1"
    readelf -h "$1" | grep -q 'ELF64'
    timeout 8 "./$1" >result
    diff -u expected result
    for mode in AST MIR; do
        "$root/run_uxb.sh" run "$src" --interpreter-backend "$mode" >raw
        sed '/^INFO:/d; /^WARN:/d; s/\r$//' raw >result
        diff -u expected result
    done
    echo "PASS $1"
}
check product 42
check hello $'Merhaba\n3'
check loop $'0\n1\n2'
check for $'1\n2\n3'
check branch 15
check literal 42 "$root/../tests/x86_emeklilik/basit.uxb"
check sum 55 "$root/../tests/wasm_model/for_loop_sum.uxb"
check output OUTPUT_ROOT_SMOKE "$root/../tests/output_policy/output_root_smoke.uxb"
check diagnostic LIVE_JSON_SMOKE "$root/../tests/diagnostics/live_json_write_smoke.uxb"
check integer_ops $'-3\n-2\n16\n-9\n20\n0\n5\n-5\n0\n5\n-1'
check six_args 91
check byref_forward $'19\n100\n109'
check byref_pair $'11\n2'
check byref_alias 10
for name in if_else_parity do_while_double select_case recursion_factorial recursion_fibonacci local_shadows_global global_scalar_func sub_counter recursive_global neg_byref_refused; do
    suite="$root/../tests/wasm_model"
    check "$name" "$(tr -d '\r' <"$suite/expected/$name.txt")" "$suite/$name.uxb"
done

check_error() {
    local name=$1 expected_error=$2 expected_stdout=$3 rc=0
    cat >"$name.uxb"
    "$root/run_uxb.sh" elf64 "$name.uxb" -o "$name"
    timeout 8 "./$name" >result 2>diagnostic || rc=$?
    test "$rc" -eq 1
    test "$(cat diagnostic)" = "$expected_error"
    test "$(cat result)" = "$expected_stdout"
    echo "PASS $name"
}
check_error divzero 'division by zero' '' <<'UXB'
DIM n AS I64 = 7
DIM d AS I64 = 0
PRINT n \ d
UXB
check_error modzero 'modulo by zero' '' <<'UXB'
DIM n AS I64 = 7
DIM d AS I64 = 0
PRINT n MOD d
UXB
check_error overflow 'integer division overflow' '0' <<'UXB'
DIM a AS I64 = 1
DIM b AS I64 = -1
a = a SHL 63
PRINT a MOD b
PRINT a \ b
UXB
printf 'PRINT 3.5\n' > unsupported.uxb
if "$root/run_uxb.sh" elf64 unsupported.uxb -o unsupported; then exit 1; fi
test ! -e unsupported
echo "PASS unsupported"
check_error nested_divzero 'division by zero' '' <<'UXB'
FUNCTION Quotient(n AS I64, d AS I64) AS I64
    RETURN n \ d
END FUNCTION
PRINT Quotient(1, 0)
UXB
cat >seven.uxb <<'UXB'
FUNCTION Many(a AS I32,b AS I32,c AS I32,d AS I32,e AS I32,f AS I32,g AS I32) AS I32
    RETURN g
END FUNCTION
PRINT Many(1,2,3,4,5,6,7)
UXB
"$root/run_uxb.sh" mir seven.uxb >raw
if "$root/run_uxb.sh" elf64 seven.uxb -o seven; then exit 1; fi
test ! -e seven
echo "PASS unsupported_stack_arguments"
cat >temporary.uxb <<'UXB'
SUB Bump(BYREF x AS I64)
    x = x + 1
END SUB
Bump(4)
UXB
if UXB_LINUX_ASM_OUT="$work/temporary.s" LD_PRELOAD="$root/out/libpathfix.so" \
    LD_LIBRARY_PATH="$root/out/lib" "${UXB:-$root/out/uxbasic}" mir temporary.uxb >raw 2>&1; then exit 1; fi
grep -Fq 'UXB_BYREF_VARIABLE_REQUIRED' raw
test ! -e temporary.s
echo "PASS unsupported_byref_temporary"
