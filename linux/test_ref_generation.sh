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

suite = Path('tests/r2_ptr_ref')
work = Path(sys.argv[1])
cases = {}
for name in ["ref_param_live","ref_choice","ref_other_live","ref_fresh","ref_owner_copy","ref_managed_string_alias_copy"]:
    source = suite / (name + '.uxb')
    (work / source.name).write_bytes(source.read_bytes())
    expected = (suite / 'expected' / (name + '.txt')).read_text(encoding='utf-8-sig')
    cases[name] = dict(engines=['AST', 'MIR', 'JS', 'WASM'], output=expected.rstrip('\r\n'))
for name in ["ref_param_bad","ref_two_bad","ref_redim_bad","ref_stale_write","ref_erase_bad"]:
    source = suite / (name + ".uxb")
    (work / source.name).write_bytes(source.read_bytes())
    cases[name] = dict(engines=["AST", "MIR", "JS", "WASM"], error="invalid or expired REF generation")
(work / 'cases.json').write_text(json.dumps(cases))
PY
python3 tests/turkce_ad/run_tests.py --uxb linux/run_uxb.sh --test-root "$work" \
    --output "$work/results" --engines AST MIR JS WASM
suite=tests/r2_ptr_ref
for name in ref_param_bad ref_param_live ref_choice ref_two_bad ref_other_live ref_fresh ref_owner_copy ref_managed_string_alias_copy ref_redim_bad ref_stale_write ref_erase_bad; do
    UXB_ELF64_LOG="$work/elf.log" linux/run_uxb.sh elf64 "$suite/$name.uxb" -o "$work/$name"
    rc=0
    timeout 10 "$work/$name" >"$work/output" 2>&1 || rc=$?
    case $name in
        *_bad|ref_stale_write)
            test "$rc" = 1
            grep -q 'invalid or expired REF generation' "$work/output"
            if grep -q 777 "$work/output"; then exit 1; fi ;;
        *)
            test "$rc" = 0
            diff -u "$suite/expected/$name.txt" "$work/output" ;;
    esac
    echo "PASS ELF64/$name"
done
