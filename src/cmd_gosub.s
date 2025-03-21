; ============================================================================
; PBasic m6502 - GOSUB Statement Execution
; ============================================================================

.segment "CODE"

.export DO_GOSUB

DO_GOSUB:
    lda MEM_GOSUB_SP
    cmp #16
    bcc :+
    jmp REPL_SYNTAX_ERROR
:

    ; Evaluate target and find line before pushing the frame
    lda #0
    sta MEM_EXPR_ERR
    jsr EVAL_EXPR
    lda MEM_EXPR_ERR
    bne @gosub_syntax_err
    jsr CHECK_EOL
    cmp #0
    bne @gosub_syntax_err

    lda SCR_ACC_0
    sta SCR_NUM
    lda SCR_ACC_1
    sta SCR_NUM+1

    jsr LINE_FIND
    cmp #0
    bne :+
    jmp REPL_UNDEFINED_LINE
:

    ; Push return frame
    lda MEM_GOSUB_SP
    asl
    tax

    lda MEM_RUN_FLAG
    beq @gosub_direct_return
    lda MEM_LINE_PTR
    sta MEM_GOSUB_STK, x
    lda MEM_LINE_PTR+1
    sta MEM_GOSUB_STK+1, x
    jmp @gosub_frame_pushed

@gosub_direct_return:
    lda #0
    sta MEM_GOSUB_STK, x
    sta MEM_GOSUB_STK+1, x

@gosub_frame_pushed:
    inc MEM_GOSUB_SP

    lda #1
    sta MEM_RUN_FLAG

    lda SCR_PTR
    sta MEM_LINE_PTR
    lda SCR_PTR+1
    sta MEM_LINE_PTR+1

    clc
    lda SCR_PTR
    adc #4
    sta MEM_TOKEN_PTR
    lda SCR_PTR+1
    adc #0
    sta MEM_TOKEN_PTR+1

    jmp REPL_DISPATCH

@gosub_syntax_err:
    jmp REPL_SYNTAX_ERROR
