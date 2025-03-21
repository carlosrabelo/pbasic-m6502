; ============================================================================
; PBasic m6502 - Command Dispatcher
; ============================================================================

.segment "CODE"

.export REPL_DISPATCH, REPL_SYNTAX_ERROR, REPL_UNDEFINED_LINE, CMD_JUMP_TABLE

REPL_SYNTAX_ERROR:
    lda #<MSG_ERROR
    sta SCR_PTR
    lda #>MSG_ERROR
    sta SCR_PTR+1
    jsr PRINT_STR
    jmp REPL_CLEAR_STATE

REPL_UNDEFINED_LINE:
    lda #<MSG_UNDEFINED_LINE
    sta SCR_PTR
    lda #>MSG_UNDEFINED_LINE
    sta SCR_PTR+1
    jsr PRINT_STR

REPL_CLEAR_STATE:
    lda #0
    sta MEM_RUN_FLAG
    sta MEM_GOSUB_SP
    sta MEM_EXPR_DEPTH
    sta MEM_EXPR_ERR
    sta MEM_TOK_ERR
    jmp REPL

; CHECK_EOL:
; Output: A = 0 if MEM_TOKEN_PTR points to 0x00, A = 1 otherwise
CHECK_EOL:
    ldy #0
    lda (MEM_TOKEN_PTR), y
    beq @ok
    lda #1
    rts
@ok:
    lda #0
    rts

REPL_DISPATCH:
    ldy #0
    lda (MEM_TOKEN_PTR), y

    ; 0x00: End of statement
    beq @disp_eol

    ; 0xC0: Stored program line
    cmp #TOK_NUMBER
    beq @disp_line_store

    ; 0xA0: Direct FREE statement
    cmp #TOK_FREE
    beq @disp_free

    ; Command tokens 0x80..0x8C
    cmp #$80
    bcc @disp_syntax_err
    cmp #$8D
    bcs @disp_syntax_err

    ; Advance MEM_TOKEN_PTR past command token
    pha
    inc MEM_TOKEN_PTR
    bne :+
    inc MEM_TOKEN_PTR+1
:
    pla

    ; Calculate jump offset: (token - 0x80) * 2
    sec
    sbc #$80
    asl
    tax
    lda CMD_JUMP_TABLE, x
    sta SCR_PTR
    lda CMD_JUMP_TABLE+1, x
    sta SCR_PTR+1
    jmp (SCR_PTR)

@disp_syntax_err:
    jmp REPL_SYNTAX_ERROR

@disp_eol:
    lda MEM_RUN_FLAG
    bne @disp_run_next
    jmp REPL

@disp_run_next:
    jmp RUN_NEXT

@disp_line_store:
    ; Numbered line entry is only valid in interactive mode
    lda MEM_RUN_FLAG
    bne @disp_syntax_err

    ; Reject line number 0
    lda MEM_TOKEN_BUF+1
    ora MEM_TOKEN_BUF+2
    beq @disp_syntax_err

    ; Non-empty body must begin with a valid command token
    lda MEM_TOKEN_BUF+3
    beq @disp_line_store_ok
    cmp #TOK_FREE
    beq @disp_line_store_ok
    cmp #$80
    bcc @disp_syntax_err
    cmp #$8D
    bcs @disp_syntax_err
@disp_line_store_ok:
    jsr LINE_STORE
    jmp REPL

@disp_free:
    inc MEM_TOKEN_PTR
    bne :+
    inc MEM_TOKEN_PTR+1
:
    jmp DO_FREE

; Command jump table for tokens 0x80..0x8C
CMD_JUMP_TABLE:
    .word DO_LET      ; 0x80
    .word DO_GOTO     ; 0x81
    .word DO_GOSUB    ; 0x82
    .word DO_PRINT    ; 0x83
    .word DO_IF       ; 0x84
    .word DO_INPUT    ; 0x85
    .word DO_RETURN   ; 0x86
    .word DO_END      ; 0x87
    .word DO_LIST     ; 0x88
    .word DO_RUN      ; 0x89
    .word DO_NEW      ; 0x8A
    .word DO_EXIT     ; 0x8B
    .word DO_REM      ; 0x8C
