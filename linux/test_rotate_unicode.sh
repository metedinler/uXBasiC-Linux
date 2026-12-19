#!/usr/bin/env bash
# Keep this focused run independent of the full R2 matrix and Windows toolchain.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 \
    --only rotations rotation_widths rotation_aliases cplen lengths grapheme
