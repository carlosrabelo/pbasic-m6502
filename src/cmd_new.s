; ============================================================================
; PBasic m6502 - NEW Command Execution
; ============================================================================

.segment "CODE"

.export DO_NEW

DO_NEW:
    jsr CHECK_EOL
    cmp #0
    bne @new_syntax_err

    jsr PROG_INIT
    jsr VAR_INIT

    lda #0
    sta MEM_RUN_FLAG
    sta MEM_GOSUB_SP
    sta MEM_LINE_PTR
    sta MEM_LINE_PTR+1

    jsr PRINT_OK
    jmp REPL

@new_syntax_err:
    jmp REPL_SYNTAX_ERROR
