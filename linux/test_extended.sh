#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --only f80 f128 def_defaults

# One unit beyond the binary64 and x87 exact-integer ranges.
cat >"$work/precision.uxb" <<'BASIC'
DIM x AS F80 = 9007199254740992
DIM y AS F128 = 4294967296
y = y * y
PRINT (x + 1) - x
PRINT (y + 1) - y
BASIC
linux/run_uxb.sh elf64 "$work/precision.uxb" -o "$work/precision"
"$work/precision" >"$work/actual"
printf '1\n1\n' | diff -u - "$work/actual"
echo 'PASS ELF64/extended_precision'
