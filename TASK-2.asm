; --- REGISTER & RAM EQUATES ---
RS      EQU P2.0
RW      EQU P2.1
ENBL    EQU P2.2
OUT_PIN EQU P1.0    ; Oscilloscope output of the difference frequency

FREQ1_H EQU 30H
FREQ1_L EQU 31H
FREQ2_H EQU 32H
FREQ2_L EQU 33H
FREQ3_H EQU 34H
FREQ3_L EQU 35H

; Reload values for Timer 0 (Output Frequency)
RELOAD_H EQU 36H
RELOAD_L EQU 37H

ORG 00H
    LJMP START

ORG 0BH ; Timer 0 Interrupt Vector
    MOV TH0, RELOAD_H
    MOV TL0, RELOAD_L
    CPL OUT_PIN
    RETI

ORG 30H
START:
    MOV SP, #70H
    ACALL LCD_INIT
    
    ; Setup Timer 0 for Background Output
    ; Mode 1 (16-bit), Interrupts enabled
    MOV TMOD, #11H  ; Timer 1 Mode 1 (Measure), Timer 0 Mode 1 (Output)
    SETB ET0        ; Enable Timer 0 Interrupt
    SETB EA         ; Enable Global Interrupts

; --- MAIN MONITORING LOOP ---
MAIN:
    ; 1. MEASURE ALL PORTS (Inputs at P2.3, P2.4, P2.5)
    ACALL SYNC_P23
    MOV FREQ1_H, R6
    MOV FREQ1_L, R7

    ACALL SYNC_P24
    MOV FREQ2_H, R6
    MOV FREQ2_L, R7

    ACALL SYNC_P25
    MOV FREQ3_H, R6
    MOV FREQ3_L, R7

    ; 2. SORT (R1=Highest, R2=2nd Highest)
    ACALL SORT_RESULTS

    ; 3. CALCULATE DIFFERENCE (R1 - R2)
    ; Result in R4:R5
    MOV A, FREQ1_L
    CLR C
    SUBB A, FREQ2_L
    MOV R5, A
    MOV A, FREQ1_H
    SUBB A, FREQ2_H
    MOV R4, A

    ; 4. UPDATE OUTPUT FREQUENCY (P1.0)
    MOV A, R4
    ORL A, R5
    JZ STOP_SIGNAL
    ACALL CALC_TIMER0_RELOAD
    SETB TR0
    SJMP UPDATE_LCD
STOP_SIGNAL:
    CLR TR0

UPDATE_LCD:
    ; 5. DISPLAY RESULTS
    ACALL REFRESH_LCD
    LJMP MAIN

; --- TIMER 0 CALCULATION ---
CALC_TIMER0_RELOAD:
    MOV RELOAD_H, #0FFH
    MOV RELOAD_L, #00H
    RET

; --- MEASUREMENT BLOCKS (Updated for P2.3, P2.4, P2.5) ---
SYNC_P23:
    SETB P2.3
    JB P2.3, $
    JNB P2.3, $
    MOV TH1, #00H
    MOV TL1, #00H
    SETB TR1
    JB P2.3, $
    JNB P2.3, $
    CLR TR1
    ACALL DO_MATH
    RET

SYNC_P24:
    SETB P2.4
    JB P2.4, $
    JNB P2.4, $
    MOV TH1, #00H
    MOV TL1, #00H
    SETB TR1
    JB P2.4, $
    JNB P2.4, $
    CLR TR1
    ACALL DO_MATH
    RET

SYNC_P25:
    SETB P2.5
    JB P2.5, $
    JNB P2.5, $
    MOV TH1, #00H
    MOV TL1, #00H
    SETB TR1
    JB P2.5, $
    JNB P2.5, $
    CLR TR1
    ACALL DO_MATH
    RET

; --- MATH ENGINE (1,000,000 / Period) ---
DO_MATH:
    MOV R1, #0FH
    MOV R2, #42H
    MOV R3, #40H
    MOV R4, TH1
    MOV R5, TL1
    MOV R6, #00H
    MOV R7, #00H
M_LOOP:
    MOV A, R3
    CLR C
    SUBB A, R5
    MOV R3, A
    MOV A, R2
    SUBB A, R4
    MOV R2, A
    MOV A, R1
    SUBB A, #00H
    MOV R1, A
    JC M_DONE
    INC R7
    MOV A, R7
    JNZ M_LOOP
    INC R6
    SJMP M_LOOP
M_DONE:
    RET

; --- LCD REFRESH ---
REFRESH_LCD:
    MOV A, #80H
    ACALL COMMAND
    MOV R6, FREQ1_H
    MOV R7, FREQ1_L
    ACALL DISP_16BIT_DEC
    MOV A, #','
    ACALL DISPLAY
    MOV R6, FREQ2_H
    MOV R7, FREQ2_L
    ACALL DISP_16BIT_DEC
    MOV A, #','
    ACALL DISPLAY
    MOV R6, FREQ3_H
    MOV R7, FREQ3_L
    ACALL DISP_16BIT_DEC
    
    MOV A, #0C0H
    ACALL COMMAND
    MOV R6, FREQ1_H
    MOV R7, FREQ1_L
    ACALL DISP_16BIT_DEC
    MOV A, #','
    ACALL DISPLAY
    MOV R6, FREQ2_H
    MOV R7, FREQ2_L
    ACALL DISP_16BIT_DEC
    RET

; --- SORTING (ASEM-51 LINE EXPANSION) ---
SORT_RESULTS:
    MOV A, FREQ1_L
    CLR C
    SUBB A, FREQ2_L
    MOV A, FREQ1_H
    SUBB A, FREQ2_H
    JNC S2
    MOV A, FREQ1_L
    XCH A, FREQ2_L
    MOV FREQ1_L, A
    MOV A, FREQ1_H
    XCH A, FREQ2_H
    MOV FREQ1_H, A
S2:
    MOV A, FREQ2_L
    CLR C
    SUBB A, FREQ3_L
    MOV A, FREQ2_H
    SUBB A, FREQ3_H
    JNC S3
    MOV A, FREQ2_L
    XCH A, FREQ3_L
    MOV FREQ2_L, A
    MOV A, FREQ2_H
    XCH A, FREQ3_H
    MOV FREQ2_H, A
S3:
    MOV A, FREQ1_L
    CLR C
    SUBB A, FREQ2_L
    MOV A, FREQ1_H
    SUBB A, FREQ2_H
    JNC SD
    MOV A, FREQ1_L
    XCH A, FREQ2_L
    MOV FREQ1_L, A
    MOV A, FREQ1_H
    XCH A, FREQ2_H
    MOV FREQ1_H, A
SD:
    RET

; --- DISPLAY HELPERS ---
DISP_16BIT_DEC:
    MOV R2, #00H
    MOV R4, #00H
    MOV R5, #100
    ACALL EXTRACT_DIGIT
    MOV A, R7
    MOV B, #10
    DIV AB
    ADD A, #30H
    ACALL DISPLAY
    MOV A, B
    ADD A, #30H
    ACALL DISPLAY
    RET

EXTRACT_DIGIT:
    MOV A, R7
    CLR C
    SUBB A, R5
    MOV R3, A
    MOV A, R6
    SUBB A, R4
    JC D_DONE
    MOV R6, A
    INC R2
    MOV A, R3
    MOV R7, A
    SJMP EXTRACT_DIGIT
D_DONE:
    MOV A, R2
    ADD A, #30H
    ACALL DISPLAY
    RET

LCD_INIT:
    MOV A, #38H
    ACALL COMMAND
    MOV A, #0EH
    ACALL COMMAND
    MOV A, #01H
    ACALL COMMAND
    RET

COMMAND:
    MOV P3, A       ; Port 3 now used for D0-D7
    CLR RS
    CLR RW
    SETB ENBL
    ACALL DELAY
    CLR ENBL
    RET

DISPLAY:
    MOV P3, A       ; Port 3 now used for D0-D7
    SETB RS
    CLR RW
    SETB ENBL
    ACALL DELAY
    CLR ENBL
    RET

DELAY:
    MOV R3, #5
DY: MOV R2, #255
    DJNZ R2, $
    DJNZ R3, DY
    RET

END
