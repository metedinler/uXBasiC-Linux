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
reject tests/slot_contract/ambiguous_event.uxb 'ambiguous TRIGGER SLOT'
reject tests/slot_contract/ambiguous_event_control.uxb 'ambiguous OFF SLOT'
reject tests/slot_contract/ambiguous_id.uxb 'TRIGGER SLOT not registered: 4'
reject tests/slot_contract/out_of_range.uxb 'TRIGGER SLOT id outside 0..255'
reject xtestx/yama4_trigger/trigger_missing_slot_should_fail_yama4.uxb 'TRIGGER SLOT not registered: KAYITSIZ'
reject xtestx/yama5_runtime_tasktable/tasktable_missing_slot_should_fail_yama5.uxb 'TRIGGER SLOT not registered: 7'
reject tests/slot_contract/stale_alias.uxb 'TRIGGER SLOT not registered: ONCEKI'
reject tests/slot_contract/stale_target.uxb 'TRIGGER target replaced: ILK'

# A duplicate is a source-located warning, not an error or program output.
for mode in AST MIR; do
    "$root/linux/run_uxb.sh" "$root/tests/r2_call_context/slot_replace.uxb" \
        --execmem --interpreter-backend "$mode" --all-diagnostics-json-out "$mode.json" >log 2>&1
    python3 - "$mode.json" <<'PY'
import json, sys
from pathlib import Path
report = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8-sig'))
assert report['error_count'] == 0
warning, = [d for d in report['diagnostics'] if d['code'] == 'UXB_SLOT_REPLACED']
assert warning['severity'] == 'warning'
assert warning['source']['line'] == 9 and warning['source']['col'] == 12
assert warning['source']['file'].endswith('slot_replace.uxb')
assert 'SLOT 5' in warning['message_en']
PY
    echo "PASS $mode UXB_SLOT_REPLACED"
done
reject tests/slot_contract/missing_on.uxb 'ON SLOT not registered: GHOST'
reject tests/slot_contract/range_off.uxb 'OFF SLOT id outside 0..255'
reject tests/slot_contract/sibling_branch.uxb 'TRIGGER SLOT not registered: 7'
reject tests/slot_contract/escaped_binding.uxb 'TRIGGER SLOT not registered: BRANCHONLY'
reject tests/slot_contract/fractional_capacity.uxb 'SLOT capacity must be a nonnegative integer literal'
reject tests/slot_contract/fractional_id.uxb 'SLOT id must be a nonnegative integer literal'
reject tests/slot_contract/fractional_trigger.uxb 'TRIGGER SLOT id must be a nonnegative integer literal'
reject tests/slot_contract/radix_id_overflow.uxb 'SLOT id outside 0..255'
for mode in AST MIR; do
    "$root/linux/run_uxb.sh" "$root/tests/slot_contract/duplicate_target.uxb" \
        --execmem --interpreter-backend "$mode" --console-mode CAPTURE \
        --program-output-out "$work/duplicate_$mode.txt"
    diff -u <(printf '1\n') "$work/duplicate_$mode.txt"
    echo "PASS $mode duplicate_target"
done
# A callback failure must not replay the EVENT through the interpreter fallback.
for mode in AST MIR; do
    status=0
    "$root/linux/run_uxb.sh" run "$root/tests/slot_contract/failed_event.uxb" \
        --interpreter-backend "$mode" >failed.log 2>&1 || status=$?
    if (( status != 5 && status != 13 )) || ! grep -q 'ASSERT failed' failed.log ||
       [[ $(grep -cx 'ONCE' failed.log) != 1 ]]; then
        cat failed.log >&2
        exit 1
    fi
    echo "PASS $mode failed_event_once"
done
