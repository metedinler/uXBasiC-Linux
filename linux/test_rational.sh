#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
src=tests/r2_numeric_surface
mkdir -p "$work/suite/expected"
cp manifests/library_types/uxmath/rational.library_type.json "$work/suite/"
cp "$src"/{lib_*,rational,rational_sign}.uxb "$work/suite/"
cp "$src"/expected/{lib_*,rational,rational_sign}.txt "$work/suite/expected/"
python3 - "$src/runtime_errors.json" >"$work/errors.json" <<'PY'
import json, sys
from pathlib import Path
data = json.loads(Path(sys.argv[1]).read_text())
print(json.dumps({key: data[key] for key in ("lib_zero", "lib_divzero")}))
PY
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$work/suite" --out "${1:-$work/results}" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --runtime-errors "$work/errors.json"
# A native-provider limit is checked separately from cross-engine semantics.
"${CXX:-g++}" linux/tests/check_rational_overflow.cpp -Llinux/out/lib -luxb_runtime \
    -Wl,-rpath,"$PWD/linux/out/lib" -o "$work/overflow"
rc=0
timeout 5 "$work/overflow" 2>"$work/diagnostic" || rc=$?
test "$rc" = 1
grep -Fxq 'RATIONAL arithmetic overflow' "$work/diagnostic"
echo 'PASS native rational overflow'
