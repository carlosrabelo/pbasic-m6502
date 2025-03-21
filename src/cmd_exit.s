; ============================================================================
; PBasic m6502 - EXIT Statement Execution
; ============================================================================

.segment "CODE"

.export DO_EXIT

DO_EXIT:
    jsr CHECK_EOL
    cmp #0
    bne :+
    .byte $02            ; 6502 KIL / JAM opcode: terminates mojave emulator
    rts
:
    jmp REPL_SYNTAX_ERROR
