#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
suite=$work/locks
mkdir -p "$suite/expected"
cp tests/r2_numeric_surface/{mutex_local,lock_distinct}.uxb "$suite/"
cp tests/compiler_consolidation/continue_lock.uxb "$suite/"
cp tests/r2_numeric_surface/expected/{mutex_local,lock_distinct,continue_lock}.txt "$suite/expected/"
cp tests/task_sync/{lock_exit_paths,lock_goto_exit,neg_lock_self_deadlock_call}.uxb "$suite/"
cp tests/task_sync/expected/{lock_exit_paths,lock_goto_exit}.txt "$suite/expected/"
python3 - <<'PY' >"$work/errors.json"
import json
with open("tests/r2_numeric_surface/runtime_errors.json") as source:
    errors = json.load(source)
key = "neg_lock_self_deadlock_call"
print(json.dumps({key: errors[key]}))
PY
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$suite" --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 --runtime-errors "$work/errors.json"
