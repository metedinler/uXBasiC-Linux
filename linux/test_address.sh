#!/usr/bin/env bash
# Keep this focused run independent of the full R2 matrix and Windows toolchain.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_address --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 \
    --only identity scalar element direct rebind unsigned lane_i8 lane_u8 lane_i16 lane_u16 lane_i32 lane_u32 lane_i64 lane_u64 lane_f32 lane_f64 copy_u8 copy_i16 copy_i32

# These checks exercise the native descriptor and logical lane bounds.
for name in expired past wrong none; do
    case $name in
        expired|none) message='invalid or expired numeric address' ;;
        past) message='numeric address out of bounds' ;;
        wrong) message='numeric address width mismatch' ;;
    esac
    linux/run_uxb.sh elf64 "linux/tests/address_$name.uxb" -o "$work/$name"
    rc=0
    timeout 8 "$work/$name" >"$work/output" 2>"$work/err" || rc=$?
    test "$rc" = 1
    test ! -s "$work/output"
    test "$(cat "$work/err")" = "$message"
    echo "PASS ELF64 address_$name"
done

python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite tests/r2_numeric_surface --out "$work/arithmetic" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64 \
    --only rawdist ptr_byte ptr_eval ptr_f80 ptr_i16 ptr_i32 ptr_i64 ptr_record
