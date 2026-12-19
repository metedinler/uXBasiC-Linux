#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/linux/out"
export UXB_MODULE_ROOT="$root"
compiler=${UXB:-"$out/uxbasic"}
launch() (
    # S-543: both interpreters must reach their own recursion guard.
    # Keep a larger caller limit and respect the OS hard limit (KiB).
    local soft hard target=131072
    soft=$(ulimit -Ss)
    hard=$(ulimit -Hs)
    if [[ $hard != unlimited ]] && (( hard < target )); then target=$hard; fi
    if [[ $soft != unlimited ]] && (( soft < target )); then ulimit -Ss "$target"; fi
    LD_LIBRARY_PATH="$out/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    LD_PRELOAD="$out/libpathfix.so${LD_PRELOAD:+:$LD_PRELOAD}" "$compiler" "$@"
)
if [[ ${1:-} != elf64 ]]; then
    unset UXB_LINUX_ASM_OUT
    launch "$@"
    exit
fi
mkdir -p "$out"
elfLog=${UXB_ELF64_LOG:-"$out/elf64.log"}
exec 3>&2 2>>"$elfLog"
trap 'echo "ELF64 derlemesi başarısız. Günlük $elfLog" >&3' ERR
if [[ $# != 4 || $3 != -o || ( $2 != @* && ! -f $2 ) || -z $4 || $2 -ef $4 || -d $4 ]]; then
    echo "Kullanım: linux/run_uxb.sh elf64 program.uxb -o program" | tee -a "$elfLog" >&3
    exit 2
fi
src=$2
if [[ $src == @* ]]; then
    # The response may name multiple input files. Never overwrite one of them.
    if [[ -e $4 || -L $4 ]]; then
        echo "ELF64 yanıt dosyası için yeni bir çıktı yolu gerekli" >&3
        exit 2
    fi
else
    src=$(realpath "$src")
fi
dest=$4
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
(
    if [[ $src == @* ]]; then
        # Let the compiler interpret the response in the caller's directory.
        UXB_LINUX_ASM_OUT="$tmp/main.s" launch "$src"
    else
        cd "$tmp"
        UXB_LINUX_ASM_OUT="$tmp/main.s" launch mir "$src"
    fi
    test -s "$tmp/main.s"
) >>"$elfLog" 2>&1
libs=()
if grep -q "^call uxb_console_" "$tmp/main.s"; then libs+=("$root/linux/elf64_console_runtime.c"); fi
if grep -Eqx "call __uxb_rt_(mutex_new|lock_mark|lock_release_to|sync_enter|sync_leave|task_[a-z_]+|file_[a-z_]+|randomize_seed|rnd_f64|timer_f64|val_f64|parse_(status|i64|f64)|rational|print_rational|(list|dict|set)_[a-z_]+|data_append|data_read|data_restore)" "$tmp/main.s"; then
    libs+=(-luxb_runtime)
fi
if grep -Eq "^call (uxc_|uxcollections_)" "$tmp/main.s"; then
    libs+=(-luxcollections)
fi
for module in uxmath uxstats uxstats2; do
    if grep -q "^call ${module}_" "$tmp/main.s"; then
        libs+=("-l$module")
    fi
done
if (( ${#libs[@]} )); then
    libs=(-L"$out/lib" "${libs[@]}" -Wl,-rpath,'$ORIGIN/lib' -Wl,-rpath,"$out/lib")
fi
if grep -q "^call uxb_vm_" "$tmp/main.s"; then libs+=("$root/linux/elf64_virtual_runtime.c"); fi
if grep -q "^call uxb_addr_" "$tmp/main.s"; then libs+=("$root/linux/elf64_address_runtime.c"); fi
if grep -q "^call uxb_extended_" "$tmp/main.s"; then libs+=("$root/linux/elf64_extended_runtime.c" -lquadmath); fi
if grep -q "^call uxb_big_" "$tmp/main.s"; then
    libs+=("$root/linux/elf64_big_runtime.c" -L"$out/lib" -luxb_bigfp -Wl,-rpath,'$ORIGIN/lib' -Wl,-rpath,"$out/lib")
fi
if grep -Eq "^call uxb_(shell_|vm_|text_|object_|each_|string_each_|big_)" "$tmp/main.s"; then
    libs+=("$root/linux/elf64_text_runtime.c")
fi
if grep -qx "call uxb_print_float" "$tmp/main.s"; then
    libs+=("$root/linux/elf64_float_runtime.c")
fi
if grep -qx "call uxb_each_open" "$tmp/main.s"; then libs+=(-DUXB_ELF_EACH); fi
if grep -Eqx "call uxb_(resize_(integer|text|record)|each_open)" "$tmp/main.s"; then
    libs+=("$root/linux/elf64_array_runtime.c")
fi
if grep -q "^call uxb_unicode_" "$tmp/main.s"; then
    libs+=("$root/linux/elf64_unicode_runtime.c" -L"$out/lib" -luxb_runtime -Wl,-rpath,'$ORIGIN/lib' -Wl,-rpath,"$out/lib")
fi
if grep -q "^call uxb_shell_" "$tmp/main.s"; then
    libs+=("$root/linux/elf64_shell_runtime.c" -L"$out/lib" -luxb_runtime -Wl,-rpath,'$ORIGIN/lib' -Wl,-rpath,"$out/lib")
fi
"${CC:-gcc}" -fPIE -pie "$tmp/main.s" "${libs[@]}" -lm -o "$tmp/program"
mv -fT -- "$tmp/program" "$dest"
