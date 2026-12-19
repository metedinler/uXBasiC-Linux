#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 - "$work" <<'PY'
import json, shutil, sys
from pathlib import Path
root = Path("tests/tip_p6_ad_20261122")
suite = Path(sys.argv[1]) / "suite"
(suite / "expected").mkdir(parents=True)
cases = json.loads((root / "cases.json").read_text(encoding="utf-8"))
for stem in ("p6_istype_alias", "p6_istype_chain", "p6_istype_sinif"):
    shutil.copyfile(root / (stem + ".uxb"), suite / (stem + ".uxb"))
    (suite / "expected" / (stem + ".txt")).write_text(
        cases[stem]["output"].rstrip("\n") + "\n", encoding="utf-8")
PY
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$work/suite" --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64
