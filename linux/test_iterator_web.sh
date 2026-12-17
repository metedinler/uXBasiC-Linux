#!/usr/bin/env bash
# Use the same source and expected output as the interpreter suite.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 - "$work" <<'PY'
import json
from pathlib import Path
import sys

suite = Path('tests/iterators')
work = Path(sys.argv[1])
cases = {}
for name in (suite / 'expected' / 'array_parity.list').read_text().split():
    source = suite / (name + '.uxb')
    (work / source.name).write_bytes(source.read_bytes())
    expected = (suite / 'expected' / (name + '.txt')).read_text(encoding='utf-8-sig')
    cases[name] = dict(engines=['AST', 'MIR', 'JS', 'WASM'], output=expected.rstrip('\r\n'))
    if "\n\n" in expected:
        cases[name]["raw_stdout"] = expected
for name in ("record_array_bounds", "record_grid_bounds", "inline_grid_bounds", "inline_ref_bounds", "inline_ref_shift_bounds", "inline_ref_multi_bounds"):
    source = suite / (name + ".uxb")
    (work / source.name).write_bytes(source.read_bytes())
    cases[name] = dict(engines=["AST", "MIR", "JS", "WASM"], error="index out of bounds")
(work / 'cases.json').write_text(json.dumps(cases))
PY
python3 tests/turkce_ad/run_tests.py --uxb linux/run_uxb.sh --test-root "$work" \
    --output "$work/results" --engines AST MIR JS WASM
