#!/usr/bin/env bash
# Run the compiler's FreeBASIC tests without linking unused interpreter modules.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$PWD/linux/out
mkdir -p "$out"
exec 3>&2 2>>"$out/numeric.log"
trap 'echo "Sayısal IR denetimi başarısız. Günlük $out/numeric.log" >&3' ERR
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
fbc=("${FBC:-fbc}")
if [[ -n ${FBC_PREFIX:-} ]]; then fbc=("$FBC_PREFIX/bin/fbc" -prefix "$FBC_PREFIX"); fi
cc=${UXB_HOST_CC:-$(command -v clang || command -v clang-19 || command -v gcc)}
python3 tools/audit_numeric_ir.py --strict --archive-baseline
"${fbc[@]}" -i . -exx tests/compiler_consolidation/numeric_ir.bas -x "$work/numeric"
"$work/numeric"
"${fbc[@]}" -p "$out/shim" -i . -exx tests/compiler_consolidation/memory_verifier.bas -x "$work/memory"
"$work/memory"
opts=(-O0 -std=gnu11 -fno-strict-aliasing -fwrapv -frounding-math -fno-math-errno -masm=intel)
if "$cc" --version | grep -qi clang; then
    opts+=(-Wno-error=implicit-function-declaration -Wno-error=int-conversion
           -Wno-error=incompatible-function-pointer-types -Wno-error=incompatible-pointer-types)
fi
for t in run_ffi_x64_call_backend run_semantic_extended_pass run_w1_semantic_pass; do
    "${fbc[@]}" -i . -i tests -m "$t" -r "tests/$t.bas" -o "$work/$t.c"
    "$cc" "${opts[@]}" -ffunction-sections -fdata-sections -c "$work/$t.c" -o "$work/$t.o"
    "${fbc[@]}" -Wl --gc-sections -m "$t" -p "$out/shim" -l dl "$work/$t.o" -x "$work/$t"
    LD_PRELOAD="$out/libpathfix.so" timeout 30 "$work/$t"
done
