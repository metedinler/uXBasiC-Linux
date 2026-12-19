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
print(json.dumps({key: errors[key] for key in ("list_missing", "dict_missing")}))
PY
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$suite" --out "$work/check" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --runtime-errors "$work/errors.json" \
    --only collection_dynamic string_keys collection_payload collection_bool list dict set typed_list typed_dict typed_set literal_set literal_dict brackets literal_nested list_missing dict_missing
