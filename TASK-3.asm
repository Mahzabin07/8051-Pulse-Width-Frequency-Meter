; --- REGISTER & RAM EQUATES ---
RS      EQU P2.0
; RW    EQU GND         ; RW is hardwired to Ground to free up P2.1
ENBL    EQU P2.2
LED1    EQU P2.1        ; Task 1 Active (Was P1.1)
LED2    EQU P2.7        ; Task 2 Active (Was P1.2)
SWITCH  EQU P2.6        ; Mode Selector (Avoids conflict with LED2 on P2.7)
OUT_PIN EQU P1.0        ; Task 2 Frequency Output (Moved as per your request)

; RAM for Task 2
FREQ1_H EQU 30H
FREQ1_L EQU 31H
FREQ2_H EQU 32H
FREQ2_L EQU 33H
FREQ3_H EQU 34H
FREQ3_L EQU 35H
RELOAD_H EQU 36H
RELOAD_L EQU 37H

ORG 00H
    LJMP START

ORG 0BH ; Timer 0 Interrupt Vector (Task 2 Output)
    MOV TH0, RELOAD_H
    MOV TL0, RELOAD_L
    CPL OUT_PIN
    RETI

ORG 50H 
START:
    MOV SP, #70H
    
    ; --- PIN INITIALIZATION ---
    SETB SWITCH     ; Configure P2.6 as input
    SETB P2.3       ; Sensor inputs
    SETB P2.4
    SETB P2.5
    
    ACALL LCD_INIT

; --- MODE MONITORING LOOP ---
MODE_POLL:
    JB SWITCH, DO_TASK1
    LJMP DO_TASK2

; =============================================
; TASK 1: DUTY CYCLE & FREQUENCY (PIN 2.3)
; =============================================
DO_TASK1:
    CLR EA          ; Disable Task 2 Interrupts
    CLR TR0         ; Stop Task 2 Output
    SETB LED1       ; LED 1 ON (P2.1)
    CLR LED2        ; LED 2 OFF (P2.7)

    ; 1. SYNC AND MEASURE
    JB P2.3, $      
    JNB P2.3, $      
    
    MOV TMOD, #10H  
    MOV TH1, #00H
    MOV TL1, #00H
    MOV R0, #00H    
    SETB TR1          

T1_WAIT_FALL:
    JNB TF1, T1_NO_OV1
    INC R0
    CLR TF1
T1_NO_OV1:
    JB P2.3, T1_WAIT_FALL 
    
    MOV R2, TH1     ; Capture High Time
    MOV R3, TL1     

T1_WAIT_RISE:
    JNB TF1, T1_NO_OV2
    INC R0
    CLR TF1
T1_NO_OV2:
    JNB P2.3, T1_WAIT_RISE
    CLR TR1          

    ; 2. FAST DUTY CYCLE MATH ( (High/Total) * 100 )
    MOV A, R2       ; High Time High Byte
    MOV B, #100
    MUL AB          
    MOV B, TH1      ; Total Period High Byte
    JZ  T1_DIV_ERR  ; Prevent divide by zero
    DIV AB          ; Result in A is %
    MOV R5, A
    SJMP T1_DISP

T1_DIV_ERR:
    MOV R5, #0

T1_DISP:
    ACALL TASK1_FREQ_MATH
    MOV A, #80H
    ACALL COMMAND
    ACALL DISP_16BIT_DEC
    MOV A, #'H'
    ACALL DISPLAY
    MOV A, #'Z'
    ACALL DISPLAY
    MOV A, #','
    ACALL DISPLAY
    MOV A, R5          
    ACALL DISP_8BIT_DEC
    MOV A, #'%'
    ACALL DISPLAY

    MOV A, #0C0H
    ACALL COMMAND
    MOV A, R0          
    JNZ T1_IS_LOWER
    MOV A, TH1
    CJNE A, #0FH, T1_CHK_TH
    MOV A, TL1
    CJNE A, #0A0H, T1_CHK_TL
    SJMP T1_IS_LOWER
T1_CHK_TH:
    JC T1_IS_HIGHER
    SJMP T1_IS_LOWER
T1_CHK_TL:
    JC T1_IS_HIGHER
T1_IS_LOWER:
    MOV DPTR, #MSG_LOW
    ACALL WRITE_STR
    SJMP T1_END
T1_IS_HIGHER:
    MOV DPTR, #MSG_HIGH
    ACALL WRITE_STR
T1_END:
    LJMP MODE_POLL

; =============================================
; TASK 2: MULTI-PORT MONITOR
; =============================================
DO_TASK2:
    SETB EA          
    SETB ET0
    MOV TMOD, #11H  
    CLR LED1        
    SETB LED2       ; LED 2 ON (P2.7)

    ACALL SYNC_P23
    MOV FREQ1_H, R6
    MOV FREQ1_L, R7
    ACALL SYNC_P24
    MOV FREQ2_H, R6
    MOV FREQ2_L, R7
    ACALL SYNC_P25
    MOV FREQ3_H, R6
    MOV FREQ3_L, R7

    ACALL SORT_RESULTS
    
    ; Difference (R4:R5)
    MOV A, FREQ1_L
    CLR C
    SUBB A, FREQ2_L
    MOV R5, A
    MOV A, FREQ1_H
    SUBB A, FREQ2_H
    MOV R4, A

    ; Output Frequency Toggle
    MOV A, R4
    ORL A, R5
    JZ T2_STOP_SIG
    MOV RELOAD_H, #0FFH 
    MOV RELOAD_L, #00H
    SETB TR0
    SJMP T2_LCD
T2_STOP_SIG:
    CLR TR0

T2_LCD:
    ACALL REFRESH_LCD
    LJMP MODE_POLL

; --- SUBROUTINES ---

TASK1_FREQ_MATH:
    MOV R1, #0FH
    MOV R2, #42H
    MOV R3, #40H
    MOV R6, #00H
    MOV R7, #00H
T1_F_LOOP:
    MOV A, R3
    CLR C
    SUBB A, TL1
    MOV R3, A
    MOV A, R2
    SUBB A, TH1
    MOV R2, A
    MOV A, R1
    SUBB A, R0
    MOV R1, A
    JC T1_F_DONE
    INC R7
    MOV A, R7
    JNZ T1_F_LOOP
    INC R6
    SJMP T1_F_LOOP
T1_F_DONE:
    RET

SYNC_P23:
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

SORT_RESULTS:
    ; (Same logic as before)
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

DISP_8BIT_DEC:
    MOV B, #10
    DIV AB
    ADD A, #30H
    ACALL DISPLAY
    MOV A, B
    ADD A, #30H
    ACALL DISPLAY
    RET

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

WRITE_STR:
    CLR A
    MOVC A, @A+DPTR
    JZ STR_END
    ACALL DISPLAY
    INC DPTR
    SJMP WRITE_STR
STR_END:
    RET

COMMAND:
    MOV P3, A
    CLR RS
    ; RW is grounded, no bit to clear
    SETB ENBL
    ACALL DELAY
    CLR ENBL
    RET

DISPLAY:
    MOV P3, A
    SETB RS
    ; RW is grounded, no bit to clear
    SETB ENBL
    ACALL DELAY
    CLR ENBL
    RET

DELAY:
    MOV R3, #10
DY1: MOV R2, #255
    DJNZ R2, $
    DJNZ R3, DY1
    RET

ORG 400H
MSG_HIGH: DB "HIGHER          ", 0
MSG_LOW:  DB "LOWER           ", 0

END
