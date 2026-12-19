#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cat >"$work/engine.uxb" <<'BASIC'
TRY
    THROW 6102
CATCH e
    PRINT e.Engine
END TRY
BASIC
linux/run_uxb.sh elf64 "$work/engine.uxb" -o "$work/engine"
"$work/engine" >"$work/actual"
printf 'ELF64\n' | diff -u - "$work/actual"
echo 'PASS ELF64/error_engine'
