#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
suite=tests/r2_numeric_surface
python3 - "$suite/runtime_errors.json" >"$work/errors.json" <<'PY'
import json, sys
from pathlib import Path
errors = json.loads(Path(sys.argv[1]).read_text())
print(json.dumps({key: errors[key] for key in ("find_start",)}))
PY
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$suite" --out "$work/check" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --runtime-errors "$work/errors.json" \
    --only find find_bytes find_nul find_start timer round round_ties randomize rng_sequence rng_high rng_reseed
