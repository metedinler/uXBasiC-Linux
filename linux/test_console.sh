#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --only cursor unicode_cursor key_state nonblocking
linux/run_uxb.sh elf64 tests/r2_numeric_surface/nonblocking.uxb -o "$work/readkeys"
printf AZ >"$work/input"
timeout 5 "$work/readkeys" <"$work/input" >"$work/keys"
printf '65\n90\n' >"$work/expected"
diff -u "$work/expected" "$work/keys"
echo 'PASS ELF64 two queued keys'
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface/keyboard --out "$work/queue" --exact-lines \
    --keyboard-queue --timeout 10 --engines AST MIR JS WASM ELF64
