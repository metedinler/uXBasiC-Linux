#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 - "$work" <<'PY'
import json, shutil, sys
from pathlib import Path
suite = Path(sys.argv[1]) / "suite"
(suite / "expected").mkdir(parents=True)
for family, names in (
        ("r2_numeric_surface", "bigi bigi_ops bigi_zero bigi_initializer bigi_boundary"),
        ("big_dispatch", "bigd bigf ball"),
        ("big_precision", "bigf128 bigf384 bigd28 ball128 mixed"),
        ("ball_interval", "divide")):
    root = Path("tests") / family
    for stem in names.split():
        shutil.copyfile(root / (stem + ".uxb"), suite / (stem + ".uxb"))
        target = suite / "expected" / (stem + ".txt")
        if family == "r2_numeric_surface":
            shutil.copyfile(root / "expected" / target.name, target)
        else:
            cases = json.loads((root / "cases.json").read_text(encoding="utf-8"))
            target.write_text(cases[stem]["output"].rstrip("\n") + "\n", encoding="utf-8")
PY
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$work/suite" --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64
