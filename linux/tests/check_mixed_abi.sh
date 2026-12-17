#!/usr/bin/env bash
# Compare both sides with GCC so symmetric register allocation errors cannot hide.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
cat >abi.c <<'C'
#include <stdint.h>
typedef int64_t I;
#define TYPES I a,float b,double c,I d,I e,float f,I g,I h,I i,I j,double k,float l,double m,float n,double o,float p,I q,double r
#define ARGS 1,1.5f,2.5,2,3,3.5f,4,5,6,7,4.5,5.5f,6.5,7.5f,8.5,9.5f,8,10.5
double c_mixed(TYPES) {
    return a+2*d+3*e+4*g+5*h+6*i+7*j+8*q+b+2*c+3*f+4*k+5*l+6*m+7*n+8*o+9*p+10*r;
}
float c_return_single(float x,double y) { return (float)(x+y); }
#ifndef TEST_CALLER
extern double elf_mixed(TYPES);
extern float elf_return_single(float,double);
int main(void) {
    if (elf_mixed(ARGS) != c_mixed(ARGS)) return 1;
    if (elf_mixed(-1,2,4,-2,5,1,3,9,-8,7,10,8,5,4,6,3,12,11) !=
        c_mixed(-1,2,4,-2,5,1,3,9,-8,7,10,8,5,4,6,3,12,11)) return 2;
    return elf_return_single(1.25f,2.5) != 3.75f;
}
#endif
C
for name in mixed return_single; do
    UXB_LINUX_ASM_OUT="$work/$name.s" LD_PRELOAD="$root/out/libpathfix.so" \
        LD_LIBRARY_PATH="$root/out/lib" "${UXB:-$root/out/uxbasic}" mir "$root/../tests/elf_stack/$name.uxb" >log
    printf '.globl elf_%s\n.set elf_%s, .Lfn1\n' "$name" "$name" >>"$name.s"
    "${CC:-gcc}" -c "$name.s" -o "$name.o"
    objcopy --redefine-sym main="uxb_$name" "$name.o" "$name.callee.o"
    sed "s/^call \\.Lfn1$/call c_$name/" "$name.s" >caller.s
    grep -qx "call c_$name" caller.s
    "${CC:-gcc}" -DTEST_CALLER abi.c caller.s "$root"/elf64_{array,float}_runtime.c -o caller
    timeout 8 ./caller >>result
done
printf '616.5\n3.75\n' >expected
diff -u expected result
echo 'PASS elf_to_c_mixed'
"${CC:-gcc}" abi.c *.callee.o "$root"/elf64_{array,float}_runtime.c -o callee
timeout 8 ./callee
echo 'PASS c_to_elf_mixed'
