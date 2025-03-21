#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

# 1. Source tracking check: every .s / .inc in src/ must be listed in .make/build.sh
if [[ -d src ]]; then
    for f in src/*.s src/*.inc; do
        if [[ -f "$f" ]]; then
            if ! grep -Fq -- "$f" .make/build.sh; then
                echo "Error: $f is not listed in .make/build.sh" >&2
                exit 1
            fi
        fi
    done
fi

echo "Source tracking check passed."

# 2. Public symbol verification
MANDATORY_SYMBOLS=(
    main
    INCHAR
    OUTCHAR
    READ_LINE
    PRINT_STR
    PRINT_TOKENS
    PROG_INIT
    LINE_FIND
    LINE_STORE
    MEM_OPEN_HOLE
    MEM_CLOSE_HOLE
    MEM_PROG_LIMIT
    VAR_INIT
    VAR_GET
    VAR_SET
    MUL16
    DIV16
    MOD16
    TOKENIZE
    MATCH_KEYWORD
    EVAL_EXPR
    EVAL_FACTOR
    EVAL_TERM
    EVAL_COND
    REPL_DISPATCH
    DO_PRINT
    DO_LET
    DO_NEW
    DO_REM
    DO_FREE
    DO_RUN
    DO_END
    DO_EXIT
    DO_GOTO
    DO_GOSUB
    DO_RETURN
    DO_IF
    DO_INPUT
)

for sym in "${MANDATORY_SYMBOLS[@]}"; do
    if ! grep -Eq "^[[:space:]]*${sym}[:[:space:]=]" src/*.s src/*.inc; then
        echo "Error: Mandatory symbol '$sym' not found in src/" >&2
        exit 1
    fi
done

echo "Public symbol verification passed (${#MANDATORY_SYMBOLS[@]} symbols checked)."

# 3. Check build
./.make/build.sh
echo "Build succeeded."

# 4. Simulator tests if an emulator binary is available
SIM_BIN=""
for candidate in "${MOJAVE_BIN:-}" mojave mojave-tty; do
    if [[ -n "$candidate" ]] && command -v "$candidate" >/dev/null 2>&1; then
        SIM_BIN="$candidate"
        break
    fi
done

if [[ -z "$SIM_BIN" ]]; then
    echo "Warning: mojave/mojave-tty not found; simulator regression tests skipped."
elif [[ -f demos/99_test.bas ]]; then
    echo "Running simulator regression test with '$SIM_BIN'..."
    OUTPUT=$(timeout 10s "$SIM_BIN" --machine m6502 --load-bin bin/pbasic.bin@0000 < demos/99_test.bas 2>&1 || true)

    ASSERTIONS=(
        "--- TEST COMPLETE ---"
        "IN SUBROUTINE!"
        "ABS OF -15 IS: 15"
        "NEG FIFTEEN IS: -15"
        "MODULO IS: 2"
        "PRIORITY IS: 14"
        "CASE: Hi"
    )
    for assertion in "${ASSERTIONS[@]}"; do
        if ! grep -Fq -- "$assertion" <<< "$OUTPUT"; then
            echo "Regression test failed: '$assertion' not found in output" >&2
            echo "$OUTPUT"
            exit 1
        fi
    done
    echo "Regression test passed (${#ASSERTIONS[@]} assertions verified)."

    run_sim() {
        local input="$1"
        printf '%b' "$input" | timeout 5s "$SIM_BIN" --machine m6502 --load-bin bin/pbasic.bin@0000 2>&1 | head -c 65536 || true
    }

    # Stray tokens in PRINT must raise an error instead of looping forever
    OUT=$(run_sim 'PRINT 1)\nEXIT\n')
    if ! grep -Fq -- "?SYNTAX ERROR" <<< "$OUT"; then
        echo "Edge test failed: stray ')' in PRINT did not raise syntax error" >&2
        echo "$OUT"
        exit 1
    fi

    # Deeply nested parentheses must fail cleanly at the stack depth limit
    NESTED="PRINT"
    for ((i = 0; i < 45; i++)); do NESTED+="("; done
    NESTED+="1"
    for ((i = 0; i < 45; i++)); do NESTED+=")"; done
    OUT=$(run_sim "${NESTED}\nPRINT 42\nEXIT\n")
    if ! grep -Fq -- "?SYNTAX ERROR" <<< "$OUT" || ! grep -Fq -- "42" <<< "$OUT"; then
        echo "Edge test failed: nested parentheses depth limit" >&2
        echo "$OUT"
        exit 1
    fi

    # Tokenized line expansion must not overflow MEM_TOKEN_BUF into MEM_VARS
    LONG_LINE="PRINT"
    for ((i = 0; i < 60; i++)); do LONG_LINE+=" 1"; done
    OUT=$(run_sim "LET A=12345\n${LONG_LINE}\nPRINT A\nEXIT\n")
    if ! grep -Fq -- "12345" <<< "$OUT" || grep -Fq -- "-1073741376" <<< "$OUT"; then
        echo "Edge test failed: token buffer overflow corrupted variables" >&2
        echo "$OUT"
        exit 1
    fi

    # NEW inside a running program must stop execution
    OUT=$(run_sim '10 PRINT "A"\n20 IF 1=1 THEN NEW\n30 PRINT "STALE"\nRUN\nEXIT\n')
    if grep -Fq -- "STALE" <<< "$OUT"; then
        echo "Edge test failed: NEW did not stop program execution" >&2
        echo "$OUT"
        exit 1
    fi

    # Failed GOSUB must not leave a stale return frame
    OUT=$(run_sim '10 PRINT "A"\n20 IF 1=1 THEN GOSUB 999\n30 PRINT "AFTER"\nRUN\nRETURN\nEXIT\n')
    if grep -Fq -- "AFTER" <<< "$OUT"; then
        echo "Edge test failed: failed GOSUB leaked a call frame" >&2
        echo "$OUT"
        exit 1
    fi

    # Out-of-range line numbers must be rejected
    OUT=$(run_sim '65536 PRINT "X"\nLIST\nEXIT\n')
    if ! grep -Fq -- "?SYNTAX ERROR" <<< "$OUT"; then
        echo "Edge test failed: out-of-range line number was accepted" >&2
        echo "$OUT"
        exit 1
    fi

    # LIST range filtering
    OUT=$(run_sim '10 PRINT "A"\n20 PRINT "B"\n30 PRINT "C"\nLIST 20-20\nEXIT\n')
    if ! grep -Fq -- "20 PRINT" <<< "$OUT" || grep -Fq -- "10 PRINT" <<< "$OUT" || grep -Fq -- "30 PRINT" <<< "$OUT"; then
        echo "Edge test failed: LIST range filtering" >&2
        echo "$OUT"
        exit 1
    fi

    # IF ... THEN <line number> acts as an implicit GOTO
    OUT=$(run_sim '10 IF 1=1 THEN 30\n20 PRINT "BAD"\n30 PRINT "GOOD"\nRUN\nEXIT\n')
    if grep -Fq -- "BAD" <<< "$OUT" || ! grep -Fq -- "GOOD" <<< "$OUT"; then
        echo "Edge test failed: IF ... THEN <line> implicit GOTO" >&2
        echo "$OUT"
        exit 1
    fi

    echo "Edge-case regression checks passed."
elif [[ -f demos/99_test.bas ]]; then
    echo "Warning: demos/99_test.bas not found; simulator regression tests skipped."
fi

echo "All checks passed."
