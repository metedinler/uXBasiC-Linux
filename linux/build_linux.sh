#!/usr/bin/env bash
# FreeBASIC 1.10.1 (Linux x86-64), clang veya gcc, binutils.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
out="$root/linux/out"
target=${1:-"$out/uxbasic"}
mkdir -p "$out/shim" "$(dirname "$target")"
# Serialize writes to the shared shim archives, main.c and main.o.
exec 9>"$out/.build.lock"
flock 9
exec 3>&2 2>>"$out/build.log"
trap 'echo "Derleme başarısız. Günlük $out/build.log" >&3' ERR
fbc=("${FBC:-fbc}")
if [[ -n ${FBC_PREFIX:-} ]]; then fbc=("$FBC_PREFIX/bin/fbc" -prefix "$FBC_PREFIX"); fi
cc=${CC:-gcc}
"$cc" -fPIC -c linux/shim/kernel32_shim.c -o "$out/shim/k32.o"
"$cc" -std=gnu11 -pthread -fPIC -c linux/shim/isolated_worker.c -o "$out/shim/worker.o"
ar rcs "$out/shim/libkernel32.a" "$out/shim/k32.o" "$out/shim/worker.o"
cp "$out/shim/libkernel32.a" "$out/shim/libkernel32.dll.a"
# Keep a concurrent test process from loading a partially written shim.
shim_stage=$(mktemp -d "$out/.pathfix.XXXXXXXX")
exe_stage=$(mktemp -d "$(dirname "$target")/.uxbasic.XXXXXXXX")
trap 'rm -rf -- "$shim_stage" "$exe_stage"' EXIT
"$cc" -fPIC -shared linux/shim/pathfix.c -o "$shim_stage/libpathfix.so" -ldl
mv -fT "$shim_stage/libpathfix.so" "$out/libpathfix.so"
# FBC'nin kendi ara çıktısı. Kaynak ve nesne dosyalarını src dışına yaz.
entry=src/main.bas
fbc+=(-d UXB_WITH_ELF64 -i "$root/linux")
"${fbc[@]}" -m main -r "$entry" -o "$out/main.c"
backend=${UXB_HOST_CC:-$(command -v clang || command -v clang-19 || command -v gcc)}
opts=(-O0 -std=gnu11 -fno-strict-aliasing -fwrapv -frounding-math -fno-math-errno -masm=intel)
if "$backend" --version | grep -qi clang; then
    opts+=(-Wno-error=implicit-function-declaration -Wno-error=int-conversion
           -Wno-error=incompatible-function-pointer-types -Wno-error=incompatible-pointer-types)
fi
"$backend" "${opts[@]}" -c "$out/main.c" -o "$out/main.o"
"$cc" -std=gnu11 -c linux/elf64_console_runtime.c -o "$exe_stage/console.o"
"${fbc[@]}" -m main -p "$out/shim" -l dl "$out/main.o" "$exe_stage/console.o" -x "$exe_stage/uxbasic"
mv -fT "$exe_stage/uxbasic" "$target"
echo "$target"
