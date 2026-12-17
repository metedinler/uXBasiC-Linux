#!/usr/bin/env bash
# Validate ownership over repeated calls and resizing beyond 65,536 elements.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
"$here/../run_uxb.sh" elf64 "$here/array_stress.uxb" -o "$work/stress"
result=$(ulimit -Ss 512 && timeout 20 "$work/stress")
test "$result" = 4200
echo "PASS 100 calls, 70001 elements, 512 KiB stack"
