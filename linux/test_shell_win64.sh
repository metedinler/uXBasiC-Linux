#!/usr/bin/env bash
# Real Windows processes via Wine. The default Z: drive maps to the host root.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
runtime=$(realpath "${1:?Supply the directory containing uxb_runtime.dll and libuxb_runtime.a}")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
cp "$runtime/uxb_runtime.dll" .
for mode in ast mir; do
    cat > "$mode.uxb" <<EOF
DIM kod AS I32
SHELL "exit 23" TIMEOUT 5000 CODEVAR kod
PRINT kod
SHELL "for /L %i in (1,1,500000) do @rem tick" TIMEOUT 50 CODEVAR kod
PRINT kod
SHELL "echo async" NOWAIT CODEVAR kod OUTPATH "Z:$work/$mode.out"
PRINT kod
EOF
    "$root/linux/run_uxb.sh" asm "$work/$mode.uxb" --x64-mode "$mode" --emit-x64-nasm-out "$mode.asm"
    "${NASM:-nasm}" -f win64 "$mode.asm" -o "$mode.obj"
    "${CCWIN:-x86_64-w64-mingw32-gcc}" "$mode.obj" -L"$runtime" -luxb_runtime -o "$mode.exe"
    timeout 15 "${WINE:-wine}" "$work/$mode.exe" | tr -d '\r' > "$mode.txt"
    diff -u <(printf '23\n124\n0\n') "$mode.txt"
    for ((i=0;i<80;i++)); do
        [[ -s $mode.out ]] && break
        sleep 0.05
    done
    tr -d '\r' < "$mode.out" | grep -qx async
    echo "PASS $mode SHELL exit 23, TIMEOUT 124, NOWAIT 0 and file output"
done
