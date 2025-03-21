#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p bin

FILES=(
    src/defs.inc
    src/strings.s
    src/variables.s
    src/math.s
    src/util.s
    src/expr.s
    src/memmgr.s
    src/lines.s
    src/tokenize.s
    src/detokenize.s
    src/io.s
    src/repl.s
    src/commands.s
    src/cmd_list.s
    src/cmd_run.s
    src/cmd_let.s
    src/cmd_goto.s
    src/cmd_gosub.s
    src/cmd_if.s
    src/cmd_input.s
    src/cmd_print.s
    src/cmd_return.s
    src/cmd_end.s
    src/cmd_new.s
    src/cmd_exit.s
    src/cmd_free.s
    src/cmd_rem.s
    src/main.s
)

TMP_ASM=$(mktemp /tmp/pbasic_XXXXXX.s)
TMP_OBJ=$(mktemp /tmp/pbasic_XXXXXX.o)
TMP_MAP=$(mktemp /tmp/pbasic_XXXXXX.map)
trap 'rm -f "$TMP_ASM" "$TMP_OBJ" "$TMP_MAP"' EXIT

# Concatenate all listed source files
for f in "${FILES[@]}"; do
    if [[ ! -f "$f" ]]; then
        echo "Error: source file '$f' listed in .make/build.sh is missing" >&2
        exit 1
    fi
    cat "$f" >> "$TMP_ASM"
    echo "" >> "$TMP_ASM"
done

if command -v ca65 >/dev/null 2>&1 && command -v ld65 >/dev/null 2>&1; then
    ca65 "$TMP_ASM" -o "$TMP_OBJ"
    ld65 -C .make/pbasic.cfg -m "$TMP_MAP" "$TMP_OBJ" -o bin/pbasic.bin

    CODE_END=$(awk '$1 == "CODE" && $2 ~ /^[0-9A-Fa-f]+$/ { print $3; exit }' "$TMP_MAP")
    if [[ -z "$CODE_END" ]]; then
        echo "Error: unable to determine CODE segment end from linker map" >&2
        exit 1
    fi
    if (( 16#$CODE_END > 16#3FFF )); then
        echo "Error: CODE segment ends at \$$CODE_END, overlapping program memory at \$4000" >&2
        exit 1
    fi
else
    echo "Error: ca65 or ld65 not found (please install cc65)" >&2
    exit 1
fi
