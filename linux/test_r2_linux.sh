#!/usr/bin/env bash
# Fresh evidence directory required. Keep test failures visible in the exit code.
set -euo pipefail
if [[ $# != 1 || -e $1 ]]; then
    echo "Kullanım: linux/test_r2_linux.sh YENİ_SONUÇ_DİZİNİ" >&2
    exit 2
fi
out=$(realpath -m "$1")
cd "$(dirname "$0")/.."
export UXB="${UXB:-$PWD/linux/out/uxbasic}"
UXB=$(realpath "$UXB")
export UXB_R2_COMPACT="${UXB_R2_COMPACT:-1}"
compiler="$PWD/linux/run_uxb.sh"
fingerprint=$(sha256sum "$compiler" "$UXB" linux/out/lib/libuxb_runtime.so)
numeric=tests/r2_numeric_surface
files=tests/r2_file_types
status=0
python3 -B "$numeric/run_tests.py" "$compiler" "$out" --linux || status=1
test -f "$out/results.json"
python3 -B "$numeric/check_internal_val.py" "$compiler" "$out" --linux || status=1
python3 -B "$files/run_tests.py" --compiler "$compiler" --out "$out/filetypes" \
    --runtime-dir linux/out/lib --linux || status=1
python3 -B "$files/check_artifacts.py" "$compiler" "$out/exports" --linux || status=1
python3 -B "$files/check_linux_imports.py" "$out/tools" || status=1
python3 -B "$numeric/check_code_addresses.py" "$out/code_addresses" || status=1
python3 -B tests/r2_data_read_restore/run_tests.py "$compiler" "$out/data" --linux || status=1
linux/build_node_shell.sh
python3 -B tests/shell_linux/check.py "$compiler" "$out/shell.json" || status=1
python3 -B tests/shell_linux/check_types.py "$compiler" "$out/shell_types.json" || status=1
python3 -B tests/elf_numeric/check_math.py "$compiler" "$out/math" || status=1
python3 -B tests/r2_import/check_negative.py "$compiler" "$out/imports" --linux || status=1
sha256sum --check <<<"$fingerprint"
python3 -B "$numeric/coverage.py" "$out" --linux
exit "$status"
