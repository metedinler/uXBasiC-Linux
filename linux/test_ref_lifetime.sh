#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
driver="$root/linux/run_uxb.sh"
suite="$root/tests/r2_ptr_ref"
export UXB_ELF64_LOG="$work/elf.log"
reject() {
    local target=$1 rc=0
    shift
    : >elf.log
    "$driver" "$@" >log 2>&1 || rc=$?
    if (( rc == 0 || rc >= 126 )) || ! grep -Fq 'REF escapes local owner' log elf.log; then
        cat log elf.log >&2
        exit 1
    fi
    echo "PASS $target $name"
}
for name in ref_local_escape ref_copy_escape ref_rebind_escape ref_branch_escape; do
    src="$suite/$name.uxb"
    for mode in AST MIR; do
        reject "$mode" run "$src" --interpreter-backend "$mode"
        reject "WIN64_$mode" asm "$src" --x64-mode "${mode,,}" --emit-x64-nasm-out check.asm
    done
    reject ELF64 elf64 "$src" -o check
    reject JS jsw "$src" --js-out check.js
    reject WASM wat "$src" --emit-wasm --wat-out check.wat --wasm-out check.wasm
done
