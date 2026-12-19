#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
"${CC:-cc}" -O2 -DUXB_NODE_SHELL -ffunction-sections -Wl,--gc-sections \
  elf64_shell_runtime.c elf64_text_runtime.c -Lout/lib -luxb_runtime \
  -Wl,-rpath,'$ORIGIN/lib' -o out/uxb-shell
