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
    : >expected
    if [[ -n $2 ]]; then printf '%s\n' "$2" >expected; fi
    "$root/run_uxb.sh" elf64 "$src" -o "$1"
    readelf -h "$1" | grep -q 'ELF64'
    timeout 8 "./$1" >result
    diff -u expected result
    for mode in AST MIR; do
        # Bound the number of diagnostic files held by this private test run.
        local artifacts
        artifacts=$(mktemp -d "$work/diagnostics.XXXXXXXX")
        "$root/run_uxb.sh" run "$src" --interpreter-backend "$mode" --out-root "$artifacts" >raw
        rm -rf -- "$artifacts"
        sed '/^INFO:/d; /^WARN:/d; s/\r$//' raw >result
        diff -u expected result
    done
    echo "PASS $1"
}
for case_name in arg_div arg_fraction file_alias file_many file_number file_truncate file_float rational rational_sign list dict set typed_list typed_dict typed_set literal_set literal_dict brackets literal_nested collection_bool collection_payload collection_dynamic string_keys rotations rotation_widths cplen grapheme lengths; do
    suite="$root/../tests/r2_numeric_surface"
    check "$case_name" "$(cat "$suite/expected/$case_name.txt")" "$suite/$case_name.uxb"
done
for name in binary_seek random_records; do
    check "$name" "$(cat "$suite/expected/$name.txt")" "$root/../tests/wasm_file_provider/$name.uxb"
done
check loop_modes_entry $'5\n5\n5\n6\n7' "$root/../tests/loop_modes/entry.uxb"
check short_circuit $'0\n0\n1\n2\n3\n4' "$root/../tests/loop_modes/short_circuit.uxb"
suite="$root/../tests/elf_text"
for src in "$suite"/*.uxb; do
    name=$(basename "$src" .uxb)
    expected=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]]["output"])' "$suite/cases.json" "$name")
    check "$name" "$expected" "$src"
done
suite="$root/../tests/native_nul"
for name in operations zero_values literal_bytes ownership fields; do
    expected=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]]["output"])' "$suite/cases.json" "$name")
    check "native_$name" "$expected" "$suite/$name.uxb"
done
suite="$root/../tests/oop_parity"
# Cases with .contains.txt expectations are diagnostic tests, not output fixtures.
for src in "$suite"/*.uxb; do
    name=$(basename "$src" .uxb)
    if [[ ! -f "$suite/expected/$name.txt" ]]; then
        test -f "$suite/expected/$name.contains.txt"
        continue
    fi
    check "$name" "$(tr -d '\r' <"$suite/expected/$name.txt")" "$src"
done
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

tasks="$root/../tests/elf_tasks"
check shared $'10\n13\n0\n14' "$tasks/shared.uxb"
check replace $'2\n4' "$tasks/replace.uxb"
check widths $'i8=-1\n1\n-1\n2\n-1\n2\n-2' "$tasks/widths.uxb"
for name in event_16 thread_17 paralel_24 pipe_33; do
    n=${name#*_}
    check "$name" "$((n * (n + 1) * (2 * n + 1) / 6))" "$root/../tests/long_triggers/$name.uxb"
done
suite="$root/../tests/typed_task_routines"
for name in 01_event_multiarg 02_pipe_named_result 03_pipe_return 04_pipe_context_names \
    05_pipe_last_assignment 06_i8_conversion 07_thread_typed_params 08_paralel_normal_body \
    09_array_param_header 09b_long_param_width 09c_function_print_parameter 09d_numeric_conversion_parity 09e_taskin_single_evaluation \
    09f_sbyte_alias 10_print_module_call_items 11_i32_narrowing_parity; do
    check "$name" "$(tr -d '\r' <"$suite/expected/$name.txt")" "$suite/$name.uxb"
done

check ties $'2\n4\n-2\n-4\n2\n-3\n-2147483648\n2147483647' "$root/../tests/elf_numeric/ties.uxb"
check collections $'2\n-2\n4294967299\n0\n1\n1\n42\n0\n13\n8\n0\n0' "$root/../tests/elf_numeric/collections.uxb"
readelf -d collections | grep -F 'libuxcollections.so' >/dev/null
test "$(nm -D --undefined-only collections | grep -cE " U (uxc_|uxcollections_)")" -eq 28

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
check_error missing_input 'file operation failed' '' <<'EOF'
OPEN "absent-input.txt" FOR INPUT AS #1
PRINT "unexpected"
EOF
check_error neg_delete_field_alias_read "field access on a null object reference" "5" <"$root/../tests/oop_parity/neg_delete_field_alias_read.uxb"
check_error neg_null_receiver_chain "method call on a null object reference: VALUE" "" <"$root/../tests/oop_parity/neg_null_receiver_chain.uxb"
check_error null_virtual "method call on a null object reference: SPEAK" "" <"$root/../tests/oop_parity/neg_null_receiver_virtual.uxb"
suite="$root/../tests/elf_text/negative"
for name in chr_negative chr_over asc_empty mid_negative; do
    expected=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]]["error"])' "$suite/cases.json" "$name")
    if [[ $name == mid_negative ]]; then expected="uncaught THROW/ASSERT $expected"; fi
    check_error "$name" "$expected" "" <"$suite/$name.uxb"
done
check literal_integer_ranges "$(printf "%s\n" -128 127 255 -32768 32767 65535 -2147483648 4294967295 -9223372036854775808 9223372036854775807 18446744073709551615 -127 254 -1)" "$root/../tests/compiler_consolidation/literal_integer_ranges.uxb"
check len_array 3 "$root/../tests/r2_len_array/len_array.uxb"
check len_array_multidim 6 "$root/../tests/r2_len_array/len_array_multidim.uxb"
check len_array_param 5 "$root/../tests/r2_len_array/len_array_param.uxb"
check len_array_redim 5 "$root/../tests/r2_len_array/len_array_redim.uxb"
for name in edge_guard axes cube shift dynamic local_resize integers scope unsigned64; do
    suite="$root/../tests/elf_arrays"
    expected=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))[sys.argv[2]]["output"])' "$suite/cases.json" "$name")
    check "$name" "$expected" "$suite/$name.uxb"
done
for name in axis_read axis_write axis_cancel; do
    check_error "$name" 'array index out of bounds' '' <"$suite/negative/$name.uxb"
done
mapfile -t array_cases < "$root/../tests/iterators/expected/array_parity.list"
for name in "${array_cases[@]}"; do
    check "$name" "$(cat "$root/../tests/iterators/expected/$name.txt")" "$root/../tests/iterators/$name.uxb"
done
check_error type_array_each_oob_negative 'array index out of bounds' '' <"$root/../tests/iterators/type_array_each_oob_negative.uxb"
check_error inline_bounds_negative 'array index out of bounds' '' <"$root/../tests/iterators/inline_bounds_negative.uxb"
check_error record_array_bounds 'array index out of bounds' '' <"$root/../tests/iterators/record_array_bounds.uxb"
check_error record_grid_bounds 'array index out of bounds' '' <"$root/../tests/iterators/record_grid_bounds.uxb"
check_error inline_grid_bounds 'array index out of bounds' '' <"$root/../tests/iterators/inline_grid_bounds.uxb"
check_error inline_ref_bounds 'array index out of bounds' '' <"$root/../tests/iterators/inline_ref_bounds.uxb"
check_error inline_ref_shift_bounds 'array index out of bounds' '' <"$root/../tests/iterators/inline_ref_shift_bounds.uxb"
check_error inline_ref_multi_bounds 'array index out of bounds' '' <"$root/../tests/iterators/inline_ref_multi_bounds.uxb"
check_error invalid_resize 'REDIM: invalid array bounds' '' <<'UXB'
DIM a(3) AS I32
DIM n AS I32 = 1
REDIM a(2 TO n) AS I32
PRINT 1
UXB
suite="$root/../tests/byref_text"
check binary_text "$(tr -d '\r' <"$suite/expected/binary_text.txt")" "$suite/binary_text.uxb"
suite="$root/../tests/byref_elements"
for name in once single forward_array local_array index_snapshot resize_snapshot; do
    check "$name" "$(tr -d '\r' <"$suite/expected/$name.txt")" "$suite/$name.uxb"
done
check_error stale_index 'array index out of bounds' '' <<'UXB'
DIM a(3) AS I32
SUB Shrink(BYREF x AS I32)
    REDIM PRESERVE a(0 TO 1) AS I32
    x = 9
END SUB
Shrink(a(2))
PRINT 1
UXB
suite="$root/../tests/array_params"
for name in element_types float_param_contexts read_write_sum lower_bound forward_nested local_array_arg shadow_global stack_argument; do
    check "$name" "$(tr -d "\r" <"$suite/expected/$name.txt")" "$suite/$name.uxb"
done
check seventh "$(printf "21\n0")" "$root/../tests/elf_arrays/seventh.uxb"
for name in oob_read oob_write oob_negative_index oob_plain_read oob_plain_write; do
    check_error "$name" "array index out of bounds" "" <"$suite/$name.uxb"
done
check_error conversion_overflow 'uncaught THROW/ASSERT 6106' '' <<'UXB'
PRINT CLNG(2147483647.5)
UXB
cat >invalid_ffi.uxb <<'UXB'
PRINT CALL(DLL, "uxcollections.dll", "uxc_list_new", I32, CDECL)
UXB
if "$root/run_uxb.sh" elf64 invalid_ffi.uxb -o invalid_ffi; then exit 1; fi
test ! -e invalid_ffi
echo "PASS invalid_ffi"
suite="$root/../tests/elf_numeric"
for module in math stats stats2; do
    name="${module}_native"
    expected=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))[sys.argv[2]]["output"])' "$suite/cases.json" "$name")
    check "$name" "$expected" "$suite/$name.uxb"
    readelf -d "$name" | grep -F "libux$module.so" >/dev/null
    nm -D --undefined-only "$name" | awk '{print $NF}' | grep "^ux${module}_" | sort >imported
    nm -D --defined-only "$root/out/lib/libux$module.so" | awk '{print $NF}' | grep "^ux${module}_" | sort >exported
    diff -u exported imported
done
for spec in 'uxstats.dll uxmath_relu F64 F64' 'uxmath.dll uxmath_relu I32 F64' 'uxmath.dll uxmath_relu F64 I32'; do
    read -r dll symbol ret signature <<<"$spec"
    printf 'PRINT CALL(DLL, "%s", "%s", %s, CDECL, "%s", 2.0)\n' "$dll" "$symbol" "$ret" "$signature" >bad_proto.uxb
    if "$root/run_uxb.sh" elf64 bad_proto.uxb -o bad_proto; then exit 1; fi
    test ! -e bad_proto
done
echo "PASS reject_bad_numeric_prototypes"
expected=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["unsigned_ops"]["output"])' "$suite/cases.json")
check unsigned_ops "$expected" "$suite/unsigned_ops.uxb"
expected=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["floats"]["output"])' "$suite/cases.json")
check floats "$expected" "$suite/floats.uxb"
check_error unsigned_divzero 'division by zero' '' <<'UXB'
DIM a AS U64 = 18446744073709551615
DIM b AS U64 = 0
PRINT a \ b
UXB
check_error unsigned_modzero 'modulo by zero' '' <<'UXB'
DIM a AS U64 = 18446744073709551615
DIM b AS U64 = 0
PRINT a MOD b
UXB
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
printf 'PRINT 3.5\n' > float_literal.uxb
check float_literal 3.5 "$work/float_literal.uxb"
printf 'PRINT STR(3.5)\n' > unsupported.uxb
if "$root/run_uxb.sh" elf64 unsupported.uxb -o unsupported; then exit 1; fi
test ! -e unsupported
echo "PASS unsupported"
check_error nested_divzero 'division by zero' '' <<'UXB'
FUNCTION Quotient(n AS I64, d AS I64) AS I64
    RETURN n \ d
END FUNCTION
PRINT Quotient(1, 0)
UXB
stack="$root/../tests/elf_stack"
check seven $'7\n-42' "$stack/seven.uxb"
check eight $'204\n30064771147' "$stack/eight.uxb"
check fifteen 1240 "$stack/fifteen.uxb"
check sixteen 1496 "$stack/sixteen.uxb"
check sixteen_ref 36 "$stack/sixteen_ref.uxb"
for n in 17 24 33 64 100; do
    expected_sum=$((n * (n + 1) * (2 * n + 1) / 6))
    for action in sum update; do
        check "$action$n" "$expected_sum" "$root/../tests/long_calls/$action$n.uxb"
    done
done
check forward $'13\n33' "$stack/forward.uxb"
check recursive 66 "$stack/recursive.uxb"
check mixed 616.5 "$stack/mixed.uxb"
check float_ref "$(printf "3.5\n14")" "$stack/float_ref.uxb"
check float_ref_stack 34 "$stack/float_ref_stack.uxb"
check return_single 3.75 "$stack/return_single.uxb"
"$root/tests/check_mixed_abi.sh"
# Independently verify both sides of the ABI against the host C compiler.
UXB_LINUX_ASM_OUT="$work/eight.s" LD_PRELOAD="$root/out/libpathfix.so" \
    LD_LIBRARY_PATH="$root/out/lib" "${UXB:-$root/out/uxbasic}" mir "$stack/eight.uxb" >raw
cat >abi.c <<'C'
#include <stdint.h>
typedef int64_t I;
I c_sum(I a,I b,I c,I d,I e,I f,I g,I h) {
    return a+2*b+3*c+4*d+5*e+6*f+7*g+8*h;
}
extern I elf_sum(I,I,I,I,I,I,I,I);
#ifndef TEST_CALLER
int main(void) {
    return elf_sum(1,2,3,4,5,6,-4294967296LL,8) != c_sum(1,2,3,4,5,6,-4294967296LL,8);
}
#endif
C
echo '.globl elf_sum' >>eight.s
echo '.set elf_sum, .Lfn1' >>eight.s
"${CC:-gcc}" -c eight.s -o eight.o
objcopy --redefine-sym main=uxb_main eight.o callee.o
"${CC:-gcc}" abi.c callee.o -o callee
timeout 8 ./callee
echo "PASS c_to_elf"
sed 's/^call \.Lfn1$/call c_sum/' eight.s >caller.s
grep -q '^call c_sum$' caller.s
"${CC:-gcc}" -DTEST_CALLER abi.c caller.s -o caller
timeout 8 ./caller >result
printf '204\n30064771147\n' >expected
diff -u expected result
echo "PASS elf_to_c"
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
