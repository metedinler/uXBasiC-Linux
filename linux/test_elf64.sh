#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
exec 3>&2 2>>"$root/out/elf-test.log"
trap 'echo "ELF64 testi başarısız. Günlük $root/out/elf-test.log" >&3' ERR
check() {
    local src="$root/tests/$1.uxb"
    printf '%s\n' "$2" >expected
    "$root/run_uxb.sh" elf64 "$src" -o "$1"
    readelf -h "$1" | grep -q 'ELF64'
    timeout 8 "./$1" >result
    diff -u expected result
    for mode in AST MIR; do
        "$root/run_uxb.sh" run "$src" --interpreter-backend "$mode" >raw
        sed '/^INFO:/d; /^WARN:/d; s/\r$//' raw >result
        diff -u expected result
    done
    echo "PASS $1"
}
check product 42
check hello $'Merhaba\n3'
check loop $'0\n1\n2'
check for $'1\n2\n3'
check branch 15
printf 'PRINT 3.5\n' > unsupported.uxb
if "$root/run_uxb.sh" elf64 unsupported.uxb -o unsupported; then exit 1; fi
test ! -e unsupported
echo "PASS unsupported"
