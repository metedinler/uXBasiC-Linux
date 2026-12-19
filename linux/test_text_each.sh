#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --only each each_nested break_each value_each static_each
