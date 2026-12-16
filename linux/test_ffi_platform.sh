#!/usr/bin/env bash
# The Linux interpreter cannot directly load Win32 system libraries.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
for fixture in adim08/positive/adim08_call_dll adim15/positive/adim15_call_dll_beep \
               adim36_full_surface/positive/32_winapi_messagebox_decl; do
    for mode in AST MIR; do
        expected=5
        if [[ $mode == MIR ]]; then expected=13; fi
        status=0
        "$root/linux/run_uxb.sh" "$root/xtestx/$fixture.bas" --execmem --interpreter-backend "$mode" >log 2>&1 || status=$?
        if [[ $status != $expected ]] || ! grep -Fq 'Win32 API unavailable on Linux' log; then
            cat log >&2
            exit 1
        fi
        echo "PASS $mode $fixture (Win32 diagnostic)"
    done
done

# Linux host equivalents use glibc directly. BEL is observable without audio.
for mode in AST MIR; do
    for fixture in wait api bell; do
        "$root/linux/run_uxb.sh" "$root/xtestx/platform/linux/$fixture.bas" \
            --execmem --interpreter-backend "$mode" >log 2>&1
        case "$fixture" in
            api) grep -Fxq POSIX_ROUTE log ;;
            bell) grep -Fq $'\a' log ;;
        esac
        echo "PASS $mode $fixture (libc.so.6)"
    done
done
