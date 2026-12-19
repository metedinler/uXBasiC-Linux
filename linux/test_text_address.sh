#!/usr/bin/env bash
# Keep this focused run independent of the full R2 matrix and Windows toolchain.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 \
    --only strptr wide wide_empty wide_lifetime
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/sadd_model --out "$work/sadd" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 \
    --only sadd_alias sadd_dword sadd_length_scan sadd_empty sadd_utf8 sadd_literal sadd_variable

for name in past write; do
    message='text address out of bounds'
    if [[ $name == write ]]; then message='read-only text address'; fi
    linux/run_uxb.sh elf64 "linux/tests/text_address_$name.uxb" -o "$work/$name"
    rc=0
    timeout 8 "$work/$name" >"$work/output" 2>"$work/err" || rc=$?
    test "$rc" = 1
    test ! -s "$work/output"
    test "$(cat "$work/err")" = "$message"
    echo "PASS ELF64 text_address_$name"
done
