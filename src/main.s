; ============================================================================
; PBasic m6502 - Main Entry Point and Bootstrap
; ============================================================================

.segment "BOOT"
    jmp main

.segment "CODE"

.export main

main:
    ; 1. Set Stack Pointer to top of page 1 ($01FF)
    ldx #$FF
    txs

    ; 2. Initialize memory limits (16 KB program space, limit at $8000)
    lda #<PROG_LIMIT
    sta MEM_PROG_LIMIT
    lda #>PROG_LIMIT
    sta MEM_PROG_LIMIT+1

    ; 3. Initial execution mode (REPL mode = 0) and runtime state
    lda #0
    sta MEM_RUN_FLAG
    sta MEM_GOSUB_SP
    sta MEM_EXPR_ERR
    sta MEM_EXPR_DEPTH
    sta MEM_TOK_ERR
    sta MEM_LINE_PTR
    sta MEM_LINE_PTR+1

    ; 4. Default PRNG seed (12345 = $3039)
    lda #<$3039
    sta MEM_RAND_SEED
    lda #>$3039
    sta MEM_RAND_SEED+1

    ; 5. Print startup banner "PBasic\n"
    lda #<MSG_BANNER
    sta SCR_PTR
    lda #>MSG_BANNER
    sta SCR_PTR+1
    jsr PRINT_STR

    ; 6. Initialize program memory linked list
    jsr PROG_INIT

    ; 7. Clear variable storage
    jsr VAR_INIT

    ; 8. Enter REPL loop
    jmp REPL

.segment "VECTORS"
    .word main ; NMI
    .word main ; RESET
    .word main ; IRQ/BRK
