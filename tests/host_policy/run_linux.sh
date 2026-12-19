#!/usr/bin/env bash
# GCC, libarchive, libzstd, libcurl, libsqlite3 and libffi development packages.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=$(mktemp -d)
trap 'rm -rf -- "$out"' EXIT
cc=${CC:-gcc}
env -u WINE python3 -B tests/host_policy/check_compiler.py linux/run_uxb.sh
probe() {
    local name=$1
    shift
    "$cc" -O1 -D_GNU_SOURCE "tests/host_policy/$name.c" "$@" -o "$out/$name"
    (cd "$out" && LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" timeout 60 "./$name")
}
probe archive -larchive
probe limits -lzstd -lcurl
"$cc" -shared -fPIC runtime_ext/uxsqlite/uxsqlite.c -lsqlite3 -o "$out/libuxsqlite.so"
probe sqlite -lffi -pthread -ldl
q=runtime_ext/uxjsruntime
v=$q/vendor/quickjs
probe deadline -I"$v" "-DCONFIG_VERSION=\"$(cat "$v/VERSION")\"" -fwrapv "$q/uxjsrt.c" \
    "$v"/{quickjs,dtoa,libregexp,libunicode,cutils}.c -pthread -lm
