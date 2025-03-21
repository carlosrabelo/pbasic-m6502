; ============================================================================
; PBasic m6502 - LIST Command Handler
; ============================================================================

.segment "CODE"

.export LIST, DO_LIST

; READ_LIST_NUMBER:
; Input: MEM_TOKEN_PTR points to TOK_NUMBER literal
; Output: SCR_NUM = 16-bit value; MEM_TOKEN_PTR advanced past 3 bytes
READ_LIST_NUMBER:
    ldy #1
    lda (MEM_TOKEN_PTR), y
    sta SCR_NUM
    iny
    lda (MEM_TOKEN_PTR), y
    sta SCR_NUM+1

    clc
    lda MEM_TOKEN_PTR
    adc #3
    sta MEM_TOKEN_PTR
    lda MEM_TOKEN_PTR+1
    adc #0
    sta MEM_TOKEN_PTR+1
    rts

LIST:
DO_LIST:
    ; Default range: all lines 1..65535
    lda #1
    sta LIST_START
    lda #0
    sta LIST_START+1
    lda #$FF
    sta LIST_END
    sta LIST_END+1

    ldy #0
    lda (MEM_TOKEN_PTR), y
    beq @list_args_done
    cmp #'-'
    beq @list_leading_dash
    cmp #TOK_NUMBER
    beq :+
    jmp @list_syntax_err
:

    jsr READ_LIST_NUMBER
    lda SCR_NUM
    sta LIST_START
    lda SCR_NUM+1
    sta LIST_START+1

    ldy #0
    lda (MEM_TOKEN_PTR), y
    beq @list_single_line
    cmp #'-'
    beq :+
    jmp @list_syntax_err
:
    inc MEM_TOKEN_PTR
    bne :+
    inc MEM_TOKEN_PTR+1
:
    ldy #0
    lda (MEM_TOKEN_PTR), y
    beq @list_args_done
    cmp #TOK_NUMBER
    beq :+
    jmp @list_syntax_err
:
    jsr READ_LIST_NUMBER
    lda SCR_NUM
    sta LIST_END
    lda SCR_NUM+1
    sta LIST_END+1
    jmp @list_args_done

@list_single_line:
    lda LIST_START
    sta LIST_END
    lda LIST_START+1
    sta LIST_END+1
    jmp @list_args_done

@list_leading_dash:
    inc MEM_TOKEN_PTR
    bne :+
    inc MEM_TOKEN_PTR+1
:
    ldy #0
    lda (MEM_TOKEN_PTR), y
    cmp #TOK_NUMBER
    beq :+
    jmp @list_syntax_err
:
    jsr READ_LIST_NUMBER
    lda SCR_NUM
    sta LIST_END
    lda SCR_NUM+1
    sta LIST_END+1

@list_args_done:
    jsr CHECK_EOL
    cmp #0
    beq :+
    jmp @list_syntax_err
:

    pha
    txa
    pha
    tya
    pha

    lda #<MEM_PROG_START
    sta SCR_BODY
    lda #>MEM_PROG_START
    sta SCR_BODY+1

@list_loop:
    ; Read next pointer at (SCR_BODY)
    ldy #0
    lda (SCR_BODY), y
    sta SCR_PTR2
    iny
    lda (SCR_BODY), y
    sta SCR_PTR2+1

    ; Check if sentinel (0x0000)
    lda SCR_PTR2
    ora SCR_PTR2+1
    beq @list_done

    ; Read line number at SCR_BODY + 2
    ldy #2
    lda (SCR_BODY), y
    sta SCR_NUM
    iny
    lda (SCR_BODY), y
    sta SCR_NUM+1

    ; Skip if line number < LIST_START
    lda SCR_NUM+1
    cmp LIST_START+1
    bcc @list_skip
    bne @list_ge_start
    lda SCR_NUM
    cmp LIST_START
    bcc @list_skip
@list_ge_start:
    ; Stop if line number > LIST_END
    lda SCR_NUM+1
    cmp LIST_END+1
    bcc @list_print
    bne @list_done
    lda SCR_NUM
    cmp LIST_END
    beq @list_print
    bcs @list_done

@list_print:
    ; 1. Print line number in decimal
    lda SCR_NUM
    sta SCR_ACC_0
    lda SCR_NUM+1
    sta SCR_ACC_1
    lda #0
    sta SCR_ACC_2
    sta SCR_ACC_3
    jsr PRINT_NUMBER

    ; 2. Print space separator
    lda #' '
    jsr OUTCHAR

    ; 3. Call PRINT_TOKENS with pointer to token body at SCR_BODY + 4
    clc
    lda SCR_BODY
    adc #4
    sta SCR_PTR
    lda SCR_BODY+1
    adc #0
    sta SCR_PTR+1
    jsr PRINT_TOKENS

    ; 4. Print newline
    jsr PRINT_CRLF

@list_skip:
    ; Advance to next line node (SCR_BODY = SCR_PTR2)
    lda SCR_PTR2
    sta SCR_BODY
    lda SCR_PTR2+1
    sta SCR_BODY+1
    jmp @list_loop

@list_done:
    pla
    tay
    pla
    tax
    pla
    lda MEM_RUN_FLAG
    bne @list_run_next
    jmp REPL

@list_run_next:
    jmp RUN_NEXT

@list_syntax_err:
    jmp REPL_SYNTAX_ERROR
