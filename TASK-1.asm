; --- REGISTER EQUATES ---
RS    EQU P2.0      
RW    EQU P2.1      
ENBL  EQU P2.2      
OUT_PIN EQU P1.5    ; Oscilloscope/Logic Output

ORG 00H
    MOV SP, #70H
    ACALL LCD_INIT

MAIN:
    ; Set input pins high to prepare for reading
    SETB P2.3         ; Connected to Arduino Pin 9
    SETB P2.4         ; Connected to Arduino Pin 10
    SETB P2.5         ; Connected to Arduino Pin 11
    
    ; 1. SYNC AND MEASURE (Updated to P2.3)
    JB P2.3, $        ; Wait for low
    JNB P2.3, $       ; Wait for high (Start of pulse)
    
    MOV TMOD, #10H    ; Timer 1, Mode 1 (16-bit)
    MOV TH1, #00H
    MOV TL1, #00H
    MOV R0, #00H      
    SETB TR1          

WAIT_FALL:
    JNB TF1, NO_OV1
    INC R0            
    CLR TF1
NO_OV1:
    JB P2.3, WAIT_FALL ; Loop while High (Monitoring P2.3)
    
    ; --- CAPTURE HIGH TIME (T_ON) ---
    MOV R2, TH1       ; R2 = T_ON High Byte
    MOV R3, TL1       ; R3 = T_ON Low Byte

WAIT_RISE:
    JNB TF1, NO_OV2
    INC R0
    CLR TF1
NO_OV2:
    JNB P2.3, WAIT_RISE ; Loop while Low (Monitoring P2.3)
    CLR TR1           ; Period complete. Total in R0:TH1:TL1

    ; --- 2. HIGH-PRECISION DUTY CYCLE ---
    MOV A, R3         
    MOV B, #100
    MUL AB            
    MOV R6, A         
    MOV R7, B         
    MOV R1, #0        

    MOV A, R2         
    MOV B, #100
    MUL AB            
    ADD A, R7         
    MOV R7, A         
    MOV A, B
    ADDC A, R1        
    MOV R1, A         

    MOV R5, #0        
    MOV A, TH1
    ORL A, TL1
    JZ  DIV_ERROR     

DUTY_LOOP:
    MOV A, R6
    CLR C
    SUBB A, TL1
    MOV R4, A         
    MOV A, R7
    SUBB A, TH1
    MOV B, A          
    MOV A, R1
    SUBB A, #0        
    JC  DUTY_FINISH   

    MOV R1, A         
    MOV R7, B  
    MOV A, R4       
    MOV R6, A         
    INC R5            
    MOV A, R5
    CJNE A, #101, DUTY_LOOP

DUTY_FINISH:
    MOV A, R5
    CJNE A, #101, DONE_DUTY
    MOV R5, #100      
    SJMP DONE_DUTY
DIV_ERROR:
    MOV R5, #0
DONE_DUTY:

    ; --- 3. FREQUENCY CALCULATION ---
    MOV R1, #0FH
    MOV R2, #42H
    MOV R3, #40H
    MOV R6, #00H      
    MOV R7, #00H      
SUB_LOOP:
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
    JC DONE_FREQ
    INC R7
    MOV A, R7
    JNZ SUB_LOOP
    INC R6
    SJMP SUB_LOOP

DONE_FREQ:
    ; --- 4. DISPLAY LINE 1 ---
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

    ; --- 5. DISPLAY LINE 2 & OUTPUT LOGIC ---
    MOV A, #0C0H
    ACALL COMMAND
    MOV A, R0          
    JNZ IS_LOWER
    MOV A, TH1
    CJNE A, #0FH, CHK_TH
    MOV A, TL1
    CJNE A, #0A0H, CHK_TL
    SJMP IS_LOWER
CHK_TH:
    JC IS_HIGHER
    SJMP IS_LOWER
CHK_TL:
    JC IS_HIGHER

IS_LOWER:
    CLR OUT_PIN       ; Signal Low on P1.5
    MOV DPTR, #MSG_LOW
    ACALL WRITE_STR
    SJMP MAIN_END
IS_HIGHER:
    SETB OUT_PIN      ; Signal High on P1.5
    MOV DPTR, #MSG_HIGH
    ACALL WRITE_STR
MAIN_END:
    LJMP MAIN

; --- SUBROUTINES ---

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
    MOV R4, #03H
    MOV R5, #0E8H
    ACALL EXTRACT_DIGIT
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
    JC DIGIT_DONE
    MOV R6, A
    INC R2
    MOV A, R3
    MOV R7, A
    SJMP EXTRACT_DIGIT
DIGIT_DONE:
    MOV A, R2
    ADD A, #30H
    ACALL DISPLAY
    RET

LCD_INIT:
    MOV A, #38H
    ACALL COMMAND
    ; --- CHANGED HERE: 0CH disables cursor and blink ---
    MOV A, #0CH       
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
    MOV P3, A         ; LCD Data bus on Port 3
    CLR RS
    CLR RW
    SETB ENBL
    ACALL DELAY
    CLR ENBL
    RET

DISPLAY:
    MOV P3, A         ; LCD Data bus on Port 3
    SETB RS
    CLR RW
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

ORG 300H
MSG_HIGH: DB "HIGHER          ", 0
MSG_LOW:  DB "LOWER           ", 0

END
