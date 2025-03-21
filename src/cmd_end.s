; ============================================================================
; PBasic m6502 - END Statement Execution
; ============================================================================

.segment "CODE"

.export DO_END

DO_END:
    jsr CHECK_EOL
    cmp #0
    bne :+
    lda #0
    sta MEM_RUN_FLAG
    sta MEM_GOSUB_SP
    jmp REPL
:
    jmp REPL_SYNTAX_ERROR
