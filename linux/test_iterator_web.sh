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
for name in ('array_each_text_mutation', 'type_array_mixed', 'type_array_nested',
             'type_array_snapshot', 'type_array_each_probe', 'array_snapshot_live_mutation',
             'array_each', 'array_each_float', 'array_each_single', 'array_each_string',
             'dynamic_array_do_each', 'dynamic_array_each'):
    source = suite / (name + '.uxb')
    (work / source.name).write_bytes(source.read_bytes())
    expected = (suite / 'expected' / (name + '.txt')).read_text(encoding='utf-8-sig')
    cases[name] = dict(engines=['AST', 'MIR', 'JS', 'WASM'], output=expected.rstrip('\r\n'))
(work / 'cases.json').write_text(json.dumps(cases))
PY
python3 tests/turkce_ad/run_tests.py --uxb linux/run_uxb.sh --test-root "$work" \
    --output "$work/results" --engines AST MIR JS WASM
