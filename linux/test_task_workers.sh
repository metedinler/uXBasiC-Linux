#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export UXB_TASK_WORKERS=${UXB_TASK_WORKERS:-2}
mkdir -p "$work/suite/expected"
add_cases() {
    local dir=$1 name
    shift
    for name in "$@"; do
        cp "tests/$dir/$name.uxb" "$work/suite/"
        cp "tests/$dir/expected/$name.txt" "$work/suite/expected/"
    done
}
add_cases r2_task_workers task_join task_shadow task_zero task_two task_group
add_cases r2_task_workers/wide task_wide spin_wide
add_cases r2_task_workers/many eleven eleven_wide
add_cases r2_task_workers/cancellation running
add_cases task_model spawn_paralel_order task_group_join task_status_wait_cancel
python3 -B tests/support/run_six_engine_parity.py --compiler linux/run_uxb.sh \
    --suite "$work/suite" --out "$work/results" --exact-lines --compact \
    --engines AST MIR JS WASM ELF64
python3 -B tests/r2_task_workers/check_negative.py linux/run_uxb.sh "$work/negative" --linux
