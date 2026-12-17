#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
out="$root/out"
kernel=$(realpath "${1:?Ranix çekirdeğini belirtin}")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
mkdir -p fs/{dev,proc,sys,run,tmp,bin,sbin,etc,lib,lib64} iso/boot/grub
cp "$(command -v busybox)" fs/bin/
ln -s busybox fs/bin/sh
cp "$out/uxbasic" fs/bin/
cp "$out/lib/libuxb_runtime.so" fs/lib/
"${CXX:-g++}" -std=c++17 "$root/../native/uxb_runtime/tests/slot_rebind.cpp" \
    -L"$out/lib" -luxb_runtime -o fs/bin/slot_rebind
cp "$out/libpathfix.so" "$out/lib/"{libuxclz.so,uxclz_smoke} fs/lib/
cp "$root/tests/product.uxb" fs/
for test in slot_toggle slot_toggle_alias slot_toggle_rebind slot_if slot_loop slot_case slot_do slot_else slot_radix slot_radix_replace slot_radix_toggle slot_independent slot_independent_replace; do
    cp "$root/../tests/r2_call_context/$test.uxb" fs/
    cp "$root/../tests/r2_call_context/expected/$test.txt" "fs/$test.expected"
done
for test in product hello loop for branch integer_ops six_args byref_forward byref_alias byref_pair recursion_factorial recursion_fibonacci; do
    src="$root/tests/$test.uxb"
    if [[ $test == recursion_* ]]; then src="$root/../tests/wasm_model/$test.uxb"; fi
    "$root/run_uxb.sh" elf64 "$src" -o "fs/$test"
    "fs/$test" >"fs/$test.expected"
done
# Reuse the checked-in oracle for all three guest execution paths.
suite="$root/../tests/iterators"
grep '^inline_ref_' "$suite/expected/array_parity.list" >fs/ref_cases
while read -r test; do
    cp "$suite/$test.uxb" "fs/$test.uxb"
    cp "$suite/expected/$test.txt" "fs/$test.expected"
    "$root/run_uxb.sh" elf64 "fs/$test.uxb" -o "fs/$test"
done <fs/ref_cases
env -u LD_LIBRARY_PATH ldd fs/bin/uxbasic fs/product fs/lib/* |
awk '/=> \/(lib|usr)/{print $3} $1~/^\//{print $1}' | sort -u |
while read -r lib; do
    mkdir -p "fs$(dirname "$lib")"
    cp -L "$lib" "fs$lib"
done
cat >fs/sbin/init <<'INIT'
#!/bin/sh
set -e
/bin/busybox uname -a
cd /tmp
for test in product hello loop for branch integer_ops six_args byref_forward byref_alias byref_pair recursion_factorial recursion_fibonacci; do
    "/$test" >result
    /bin/busybox cmp result "/$test.expected"
    echo "ELF PASS $test"
done
while read -r test; do
    "/$test" >result
    /bin/busybox cmp result "/$test.expected"
    echo "ELF PASS $test"
done </ref_cases
LD_LIBRARY_PATH=/lib /lib/uxclz_smoke
echo 'SO PASS'
LD_LIBRARY_PATH=/lib /bin/slot_rebind
export LD_LIBRARY_PATH=/lib
for mode in AST MIR; do
    LD_PRELOAD=/lib/libpathfix.so /bin/uxbasic run /product.uxb --interpreter-backend "$mode" >result
    /bin/busybox cat result
    /bin/busybox grep -qx 42 result
    echo "PASS $mode"
    for test in $(/bin/busybox cat /ref_cases) slot_toggle slot_toggle_alias slot_toggle_rebind slot_if slot_loop slot_case slot_do slot_else slot_radix slot_radix_replace slot_radix_toggle slot_independent slot_independent_replace; do
        LD_PRELOAD=/lib/libpathfix.so /bin/uxbasic run "/$test.uxb" --interpreter-backend "$mode" >raw
        /bin/busybox sed '/^INFO:/d; /^WARN:/d' raw >result
        /bin/busybox cmp result "/$test.expected"
        echo "PASS $mode $test"
    done
done
echo UXB_RANIX_OK
/bin/busybox poweroff -f
INIT
chmod +x fs/sbin/init
(cd fs; find . -print0 | cpio --null -o --format=newc --owner=0:0) >iso/boot/initramfs.cpio
cp "$kernel" iso/boot/ranix.elf
cat >iso/boot/grub/grub.cfg <<'CFG'
set timeout=0
menuentry "Ranix" {
 multiboot2 /boot/ranix.elf ranix.splash=0
 module2 /boot/initramfs.cpio
}
CFG
grub-mkrescue -d "${GRUB_DIR:-/usr/lib/grub/i386-pc}" --xorriso="$(command -v xorriso)" -o guest.iso iso >"$out/grub.log" 2>&1
args=()
if [[ -n ${QEMU_BIOS:-} ]]; then args+=(-bios "$QEMU_BIOS"); fi
if [[ -n ${QEMU_DATA:-} ]]; then args+=(-L "$QEMU_DATA"); fi
timeout "${UXB_RANIX_TIMEOUT:-180}" qemu-system-x86_64 "${args[@]}" -accel tcg -cpu max -m 1G -smp 2 -nic none -vga none -display none -serial stdio -monitor none -no-reboot -boot d -cdrom guest.iso >"$out/ranix.log" 2>&1 || test $? = 124
grep -aE 'PASS|UXB_RANIX_OK' "$out/ranix.log" || true
grep -aq UXB_RANIX_OK "$out/ranix.log"
