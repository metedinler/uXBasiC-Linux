#!/usr/bin/env bash
# Keep this focused run independent of the full R2 matrix and Windows toolchain.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 \
    --only virtual_b virtual_w virtual_d virtual_q virtual_plain virtual_saved virtual_string virtual_block virtual_cross unsafe_nested offset offset_memory offset_auto offset_chain offset_branch offset_routine offset_recursive offset_local_memory

for name in past copy text; do
    message='virtual memory out of bounds'
    if [[ $name == text ]]; then message='virtual text source too short'; fi
    linux/run_uxb.sh elf64 "linux/tests/vm_$name.uxb" -o "$work/$name"
    rc=0
    timeout 8 "$work/$name" >"$work/output" 2>"$work/err" || rc=$?
    test "$rc" = 1
    test ! -s "$work/output"
    test "$(cat "$work/err")" = "$message"
    echo "PASS ELF64 vm_$name"
done
