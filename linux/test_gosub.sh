#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
suite=tests/r2_numeric_surface
python3 - "$suite/runtime_errors.json" >"$work/errors.json" <<'PY'
import json, sys
with open(sys.argv[1]) as source:
    print(json.dumps({"empty_return": json.load(source)["empty_return"]}))
PY
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$suite" --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --runtime-errors "$work/errors.json" \
    --only labels nested_sub empty_return
