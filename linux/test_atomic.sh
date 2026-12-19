#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/suite/expected"
cp tests/task_sync/atomic_methods.uxb tests/r2_numeric_surface/{steps,divide_signed}.uxb "$work/suite/"
cp tests/task_sync/expected/atomic_methods.txt tests/r2_numeric_surface/expected/{steps,divide_signed}.txt "$work/suite/expected/"
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$work/suite" --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64
