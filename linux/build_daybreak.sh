#!/usr/bin/env bash
# Linux native libraries used by the Daybreak policy suite.
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-linux/out/lib}
mkdir -p "$out"
work=$(mktemp -d "$out/.daybreak.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
build() {
    local lib=$1
    shift
    "${CC:-gcc}" -O1 -shared -fPIC -Wl,-z,defs -Wl,-soname,"lib$lib.so" "$@" -o "$work/lib$lib.so"
}
build uxarchive runtime_ext/uxarchive/uxarchive.c -larchive
build uxhttp runtime_ext/uxhttp/uxhttp.c -lcurl
build uxsqlite runtime_ext/uxsqlite/uxsqlite.c -lsqlite3
build uxffi -D_GNU_SOURCE runtime_ext/uxffi/uxffi.c -lffi -ldl -pthread
q=runtime_ext/uxjsruntime
v=$q/vendor/quickjs
build uxjsrt -D_GNU_SOURCE -I"$v" "-DCONFIG_VERSION=\"$(cat "$v/VERSION")\"" -fwrapv "$q/uxjsrt.c" \
    "$v"/{quickjs,dtoa,libregexp,libunicode,cutils}.c -pthread -lm
mv -f "$work"/*.so "$out/"
