#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
reject() {
    local mode status
    for mode in AST MIR; do
        status=0
        "$root/linux/run_uxb.sh" "$root/$1" --execmem --interpreter-backend "$mode" >log 2>&1 || status=$?
        if (( status == 0 || status >= 126 )) || ! grep -Fq "semantic: $2" log; then
            cat log >&2
            exit 1
        fi
        echo "PASS $mode $1"
    done
}
reject tests/slot_contract/duplicate_target.uxb 'TRIGGER SLOT requires a unique target and id'
reject tests/slot_contract/ambiguous_id.uxb 'ambiguous TRIGGER SLOT'
reject tests/slot_contract/out_of_range.uxb 'TRIGGER SLOT id outside 0..255'
reject xtestx/yama4_trigger/trigger_missing_slot_should_fail_yama4.uxb 'TRIGGER SLOT not registered: KAYITSIZ'
reject xtestx/yama5_runtime_tasktable/tasktable_missing_slot_should_fail_yama5.uxb 'TRIGGER SLOT not registered: 7'
