; ============================================================
; SNAKE ARCADE - Proyecto Ensamblador x86 DOS
; Compatible con: TASM, DOSBox
: PROYECTO SNAKE V.1.0
; ============================================================

.MODEL SMALL
.STACK 200h

; ============================================================
; CONSTANTES
; ============================================================
BOARD_X         EQU 10
BOARD_Y         EQU 3
BOARD_W         EQU 40
BOARD_H         EQU 20
MAX_LENGTH      EQU 200
MAX_OBS         EQU 30
INITIAL_SPEED   EQU 6

COLOR_BORDER    EQU 0Ch
COLOR_SNAKE_H   EQU 0Ah
COLOR_SNAKE_B   EQU 02h
COLOR_FOOD      EQU 0Ch
COLOR_OBS       EQU 06h
COLOR_BG        EQU 00h
COLOR_TITLE     EQU 0Dh
COLOR_INFO      EQU 0Bh
COLOR_SCORE     EQU 0Eh
COLOR_GAMEOVER  EQU 0Ch
COLOR_PANEL     EQU 02h
COLOR_HS        EQU 0Eh

DIR_UP          EQU 0
DIR_DOWN        EQU 1
DIR_LEFT        EQU 2
DIR_RIGHT       EQU 3

KEY_UP          EQU 48h
KEY_DOWN        EQU 50h
KEY_LEFT        EQU 4Bh
KEY_RIGHT       EQU 4Dh
KEY_P           EQU 19h
KEY_R           EQU 13h
KEY_ESC         EQU 01h

; ============================================================
.DATA
; ============================================================

snake_x         DB  MAX_LENGTH DUP(0)
snake_y         DB  MAX_LENGTH DUP(0)
snake_len       DW  3
snake_dir       DB  DIR_RIGHT
next_dir        DB  DIR_RIGHT

food_x          DB  20
food_y          DB  10

obs_x           DB  MAX_OBS DUP(0FFh)
obs_y           DB  MAX_OBS DUP(0)
obs_count       DB  0

score           DW  0
hi_score        DW  550
level           DB  1
apples_eaten    DB  0
speed_ticks     DB  INITIAL_SPEED
game_state      DB  0

hs_names        DB  'ANOM  ', 'BILL  ', 'MAX   ', 'ELON  ', 'MAV   '
                DB  'ELON  ', 'BILL  ', 'MAX   ', 'ELON  ', 'BILL  '
hs_scores       DW  550, 540, 290, 240, 190, 180, 170, 150, 150, 120

str_title       DB  '*** SNAKE ARCADE ***$'
str_subtitle    DB  'PROYECTO ENSAMBLADOR$'
str_score_lbl   DB  'PUNTAJE:$'
str_hi_lbl      DB  'HIGHSCORE:$'
str_level_lbl   DB  'NIVEL:$'
str_len_lbl     DB  'LONG:$'
str_gameover    DB  '  GAME OVER!  $'
str_restart     DB  ' [R] REINICIAR  [ESC] SALIR $'
str_menu_title  DB  '  SNAKE ARCADE  $'
str_menu_inst1  DB  'USA FLECHAS PARA MOVER$'
str_menu_inst2  DB  '[P] PAUSA  [R] REINICIAR$'
str_menu_inst3  DB  '[ESC] SALIR$'
str_menu_start  DB  '  PRESIONA CUALQUIER TECLA  $'
str_paused      DB  '  === PAUSA ===  $'
str_hs_title    DB  'HIGH SCORES$'
str_int_list    DB  'int 21h | int 16h | int 10h | int 1Ah$'
str_made        DB  'HECHO CON <3 EN ENSAMBLADOR$'
str_controls    DB  'CTRL: FLECHAS P=PAUSA R=REINICIAR$'

num_buf         DB  6 DUP(' '), '$'

rand_seed       DW  1234h
tick_count      DB  0
moved_flag      DB  0
last_scan       DB  0
last_ascii      DB  0
last_tick       DW  0

; ============================================================
.CODE
; ============================================================
MAIN PROC
    MOV  AX, @DATA
    MOV  DS, AX
    MOV  ES, AX

    MOV  AH, 00h
    MOV  AL, 03h
    INT  10h

    MOV  AH, 01h
    MOV  CH, 20h
    MOV  CL, 00h
    INT  10h

    MOV  AX, 0000h
    INT  33h

    CALL SHOW_MENU
    CALL WAIT_KEY

GAME_LOOP:
    CALL INIT_GAME
    CALL DRAW_BOARD

PLAY_LOOP:
    CALL READ_KEY

    CMP  BYTE PTR [game_state], 3
    JE   GAME_OVER_STATE

    CMP  BYTE PTR [game_state], 2
    JE   PAUSED_STATE

    CALL WAIT_TICK
    CMP  AX, 0
    JE   PLAY_LOOP

    CALL MOVE_SNAKE

    CMP  BYTE PTR [game_state], 3
    JE   GAME_OVER_STATE

    CALL DRAW_SNAKE
    CALL DRAW_FOOD
    CALL UPDATE_SCORE_PANEL

    JMP  PLAY_LOOP

PAUSED_STATE:
    CALL DRAW_PAUSED
    CALL WAIT_KEY_BLOCKING
    CMP  AL, 'p'
    JE   RESUME_GAME
    CMP  AL, 'P'
    JE   RESUME_GAME
    CMP  BYTE PTR [last_scan], KEY_P
    JE   RESUME_GAME
    CMP  BYTE PTR [last_scan], KEY_ESC
    JE   EXIT_GAME
    JMP  PAUSED_STATE

RESUME_GAME:
    MOV  BYTE PTR [game_state], 1
    CALL DRAW_BOARD
    CALL DRAW_SNAKE
    CALL DRAW_FOOD
    JMP  PLAY_LOOP

GAME_OVER_STATE:
    CALL CHECK_HISCORE
    CALL DRAW_GAMEOVER
    CALL WAIT_KEY_BLOCKING
    CMP  BYTE PTR [last_scan], KEY_R
    JE   GO_RESTART
    CMP  BYTE PTR [last_scan], KEY_ESC
    JE   EXIT_GAME
    CMP  AL, 'r'
    JE   GO_RESTART
    CMP  AL, 'R'
    JE   GO_RESTART
    JMP  GAME_OVER_STATE
GO_RESTART:
    JMP  GAME_LOOP

EXIT_GAME:
    MOV  AH, 01h
    MOV  CH, 06h
    MOV  CL, 07h
    INT  10h

    MOV  AH, 00h
    MOV  AL, 03h
    INT  10h

    MOV  AH, 4Ch
    MOV  AL, 00h
    INT  21h
MAIN ENDP

; ============================================================
INIT_GAME PROC
    MOV  AH, 00h
    MOV  AL, 03h
    INT  10h

    ; FIX: BYTE PTR en todas las asignaciones a arrays indexados
    MOV  BYTE PTR [snake_x], 14
    MOV  BYTE PTR [snake_x+1], 13
    MOV  BYTE PTR [snake_x+2], 12
    MOV  BYTE PTR [snake_y], 10
    MOV  BYTE PTR [snake_y+1], 10
    MOV  BYTE PTR [snake_y+2], 10
    MOV  WORD PTR [snake_len], 3
    MOV  BYTE PTR [snake_dir], DIR_RIGHT
    MOV  BYTE PTR [next_dir], DIR_RIGHT

    MOV  WORD PTR [score], 0
    MOV  BYTE PTR [level], 1
    MOV  BYTE PTR [apples_eaten], 0
    MOV  BYTE PTR [speed_ticks], INITIAL_SPEED
    MOV  BYTE PTR [game_state], 1
    MOV  BYTE PTR [tick_count], 0
    MOV  BYTE PTR [moved_flag], 0

    CALL PLACE_OBSTACLES
    CALL PLACE_FOOD

    RET
INIT_GAME ENDP

; ============================================================
PLACE_FOOD PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

PF_RETRY:
    CALL RAND
    MOV  AH, 0
    MOV  BH, 0
    MOV  BL, AL
    MOV  DL, BOARD_W - 2
    DIV  DL
    ADD  AH, 1
    MOV  BYTE PTR [food_x], AH

    CALL RAND
    MOV  AH, 0
    MOV  BH, 0
    MOV  BL, AL
    MOV  DL, BOARD_H - 2
    DIV  DL
    ADD  AH, 1
    MOV  BYTE PTR [food_y], AH

    CALL CHECK_FOOD_SNAKE
    CMP  AX, 1
    JE   PF_RETRY

    CALL CHECK_FOOD_OBS
    CMP  AX, 1
    JE   PF_RETRY

    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
PLACE_FOOD ENDP

; ============================================================
PLACE_OBSTACLES PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  CX, MAX_OBS
    MOV  SI, 0
PO_CLEAR:
    MOV  BYTE PTR [obs_x + SI], 0FFh
    MOV  BYTE PTR [obs_y + SI], 0
    INC  SI
    LOOP PO_CLEAR

    MOV  AL, BYTE PTR [level]
    MOV  AH, 0
    MOV  BL, 2
    MUL  BL
    ADD  AL, 2
    CMP  AL, MAX_OBS
    JBE  PO_OK
    MOV  AL, MAX_OBS - 1
PO_OK:
    MOV  BYTE PTR [obs_count], AL
    MOV  CH, 0
    MOV  CL, AL
    MOV  SI, 0

PO_LOOP:
    PUSH CX

    CALL RAND
    MOV  AH, 0
    MOV  BL, BOARD_W - 4
    DIV  BL
    ADD  AH, 2
    CMP  AH, 12
    JB   PO_X_OK
    CMP  AH, 16
    JA   PO_X_OK
    ADD  AH, 5
PO_X_OK:
    MOV  BYTE PTR [obs_x + SI], AH

    CALL RAND
    MOV  AH, 0
    MOV  BL, BOARD_H - 4
    DIV  BL
    ADD  AH, 2
    CMP  AH, 8
    JB   PO_Y_OK
    CMP  AH, 12
    JA   PO_Y_OK
    ADD  AH, 4
PO_Y_OK:
    MOV  BYTE PTR [obs_y + SI], AH

    INC  SI
    POP  CX
    LOOP PO_LOOP

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
PLACE_OBSTACLES ENDP

; ============================================================
DRAW_BOARD PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  DH, 0
    MOV  DL, 25
    MOV  BH, COLOR_TITLE
    CALL SET_CURSOR
    MOV  DX, OFFSET str_title
    MOV  AH, 09h
    INT  21h

    MOV  DH, 1
    MOV  DL, 22
    MOV  BH, COLOR_INFO
    CALL SET_CURSOR
    MOV  DX, OFFSET str_subtitle
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y - 1
    MOV  DL, BOARD_X - 1
    MOV  BH, COLOR_BORDER
    CALL SET_CURSOR
    MOV  AL, '+'
    CALL PRINT_CHAR
    MOV  CX, BOARD_W
DB_TOP:
    MOV  AL, '-'
    CALL PRINT_CHAR
    LOOP DB_TOP
    MOV  AL, '+'
    CALL PRINT_CHAR

    MOV  CL, BOARD_H
    MOV  DH, BOARD_Y
DB_SIDES:
    PUSH CX
    MOV  DL, BOARD_X - 1
    MOV  BH, COLOR_BORDER
    CALL SET_CURSOR
    MOV  AL, '|'
    CALL PRINT_CHAR

    MOV  CX, BOARD_W
    MOV  BH, COLOR_BG
DB_FILL:
    MOV  AL, ' '
    CALL PRINT_CHAR
    LOOP DB_FILL

    MOV  DL, BOARD_X + BOARD_W
    MOV  BH, COLOR_BORDER
    CALL SET_CURSOR
    MOV  AL, '|'
    CALL PRINT_CHAR

    INC  DH
    POP  CX
    LOOP DB_SIDES

    MOV  DL, BOARD_X - 1
    MOV  BH, COLOR_BORDER
    CALL SET_CURSOR
    MOV  AL, '+'
    CALL PRINT_CHAR
    MOV  CX, BOARD_W
DB_BOT:
    MOV  AL, '-'
    CALL PRINT_CHAR
    LOOP DB_BOT
    MOV  AL, '+'
    CALL PRINT_CHAR

    CALL DRAW_LEFT_PANEL
    CALL DRAW_RIGHT_PANEL

    MOV  DH, BOARD_Y + BOARD_H + 2
    MOV  DL, 5
    MOV  BH, COLOR_INFO
    CALL SET_CURSOR
    MOV  DX, OFFSET str_controls
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y + BOARD_H + 3
    MOV  DL, 18
    MOV  BH, COLOR_PANEL
    CALL SET_CURSOR
    MOV  DX, OFFSET str_made
    MOV  AH, 09h
    INT  21h

    CALL DRAW_OBSTACLES
    CALL DRAW_FOOD
    CALL DRAW_SNAKE
    CALL UPDATE_SCORE_PANEL

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_BOARD ENDP

; ============================================================
DRAW_LEFT_PANEL PROC
    PUSH AX
    PUSH BX
    PUSH DX

    MOV  DH, BOARD_Y
    MOV  DL, 0
    MOV  BH, COLOR_TITLE
    CALL SET_CURSOR
    MOV  DX, OFFSET str_score_lbl
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y + 3
    MOV  DL, 0
    MOV  BH, COLOR_SCORE
    CALL SET_CURSOR
    MOV  DX, OFFSET str_hi_lbl
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y + 6
    MOV  DL, 0
    MOV  BH, COLOR_INFO
    CALL SET_CURSOR
    MOV  DX, OFFSET str_level_lbl
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y + 9
    MOV  DL, 0
    MOV  BH, COLOR_PANEL
    CALL SET_CURSOR
    MOV  DX, OFFSET str_len_lbl
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y + 13
    MOV  DL, 0
    MOV  BH, COLOR_PANEL
    CALL SET_CURSOR
    MOV  DX, OFFSET str_int_list
    MOV  AH, 09h
    INT  21h

    POP  DX
    POP  BX
    POP  AX
    RET
DRAW_LEFT_PANEL ENDP

; ============================================================
; DRAW_RIGHT_PANEL - FIX: indexacion con BX en lugar de SI*2
; ============================================================
DRAW_RIGHT_PANEL PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  DH, BOARD_Y
    MOV  DL, 55
    MOV  BH, COLOR_HS
    CALL SET_CURSOR
    MOV  DX, OFFSET str_hs_title
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y + 1
    MOV  DL, 52
    MOV  BH, COLOR_BORDER
    CALL SET_CURSOR
    MOV  AL, '#'
    CALL PRINT_CHAR
    MOV  AL, ' '
    CALL PRINT_CHAR
    MOV  AL, 'N'
    CALL PRINT_CHAR
    MOV  AL, 'O'
    CALL PRINT_CHAR
    MOV  AL, 'M'
    CALL PRINT_CHAR
    MOV  AL, 'B'
    CALL PRINT_CHAR
    MOV  AL, ' '
    CALL PRINT_CHAR
    MOV  AL, 'P'
    CALL PRINT_CHAR
    MOV  AL, 'T'
    CALL PRINT_CHAR
    MOV  AL, 'S'
    CALL PRINT_CHAR

    MOV  SI, 0
    MOV  CX, 10
    MOV  DH, BOARD_Y + 2

DRP_LOOP:
    PUSH CX
    MOV  DL, 52
    MOV  BH, COLOR_INFO
    CMP  SI, 0
    JNE  DRP_NOT_FIRST
    MOV  BH, COLOR_SCORE
DRP_NOT_FIRST:
    CALL SET_CURSOR

    ; Numero rank
    PUSH BX
    MOV  BX, SI
    MOV  AL, BL
    POP  BX
    ADD  AL, '1'
    CALL PRINT_CHAR
    MOV  AL, ' '
    CALL PRINT_CHAR

    ; Nombre: FIX - usar BX para calcular offset (TASM no soporta SI*6)
    PUSH SI
    MOV  AX, SI
    MOV  BX, 6
    MUL  BX                     ; AX = SI * 6
    ADD  AX, OFFSET hs_names
    MOV  SI, AX
    MOV  CX, 6
DRP_NAME:
    MOV  AL, [SI]
    INC  SI
    CALL PRINT_CHAR
    LOOP DRP_NAME
    POP  SI

    MOV  AL, ' '
    CALL PRINT_CHAR

    ; Score: FIX - usar BX para indexar word array (TASM no soporta SI*2 directo)
    MOV  BX, SI
    SHL  BX, 1                  ; BX = SI * 2
    MOV  AX, WORD PTR [hs_scores + BX]
    CALL PRINT_NUM

    INC  SI
    INC  DH
    POP  CX
    LOOP DRP_LOOP

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_RIGHT_PANEL ENDP

; ============================================================
UPDATE_SCORE_PANEL PROC
    PUSH AX
    PUSH BX
    PUSH DX

    MOV  DH, BOARD_Y + 1
    MOV  DL, 0
    MOV  BH, COLOR_SCORE
    CALL SET_CURSOR
    MOV  AX, WORD PTR [score]
    CALL PRINT_NUM

    MOV  DH, BOARD_Y + 4
    MOV  DL, 0
    MOV  BH, COLOR_SCORE
    CALL SET_CURSOR
    MOV  AX, WORD PTR [hi_score]
    CALL PRINT_NUM

    MOV  DH, BOARD_Y + 7
    MOV  DL, 0
    MOV  BH, COLOR_INFO
    CALL SET_CURSOR
    MOV  AH, 0
    MOV  AL, BYTE PTR [level]
    CALL PRINT_NUM

    MOV  DH, BOARD_Y + 10
    MOV  DL, 0
    MOV  BH, COLOR_PANEL
    CALL SET_CURSOR
    MOV  AX, WORD PTR [snake_len]
    CALL PRINT_NUM

    POP  DX
    POP  BX
    POP  AX
    RET
UPDATE_SCORE_PANEL ENDP

; ============================================================
DRAW_SNAKE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  CX, WORD PTR [snake_len]
    MOV  SI, 0

DS_LOOP:
    PUSH CX

    MOV  AL, BYTE PTR [snake_x + SI]
    ADD  AL, BOARD_X
    MOV  DL, AL

    MOV  AL, BYTE PTR [snake_y + SI]
    ADD  AL, BOARD_Y
    MOV  DH, AL

    CMP  SI, 0
    JNE  DS_BODY
    MOV  BH, COLOR_SNAKE_H
    CALL SET_CURSOR
    MOV  AL, 'O'
    CALL PRINT_CHAR
    JMP  DS_NEXT
DS_BODY:
    MOV  BH, COLOR_SNAKE_B
    CALL SET_CURSOR
    MOV  AL, '#'
    CALL PRINT_CHAR

DS_NEXT:
    INC  SI
    POP  CX
    LOOP DS_LOOP

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_SNAKE ENDP

; ============================================================
DRAW_FOOD PROC
    PUSH AX
    PUSH BX
    PUSH DX

    MOV  AL, BYTE PTR [food_x]
    ADD  AL, BOARD_X
    MOV  DL, AL
    MOV  AL, BYTE PTR [food_y]
    ADD  AL, BOARD_Y
    MOV  DH, AL
    MOV  BH, COLOR_FOOD
    CALL SET_CURSOR
    MOV  AL, '*'
    CALL PRINT_CHAR

    POP  DX
    POP  BX
    POP  AX
    RET
DRAW_FOOD ENDP

; ============================================================
DRAW_OBSTACLES PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  CH, 0
    MOV  CL, BYTE PTR [obs_count]
    CMP  CX, 0
    JE   DO_DONE
    MOV  SI, 0

DO_LOOP:
    PUSH CX
    MOV  AL, BYTE PTR [obs_x + SI]
    CMP  AL, 0FFh
    JE   DO_SKIP

    ADD  AL, BOARD_X
    MOV  DL, AL
    MOV  AL, BYTE PTR [obs_y + SI]
    ADD  AL, BOARD_Y
    MOV  DH, AL
    MOV  BH, COLOR_OBS
    CALL SET_CURSOR
    MOV  AL, '+'
    CALL PRINT_CHAR

DO_SKIP:
    INC  SI
    POP  CX
    LOOP DO_LOOP

DO_DONE:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_OBSTACLES ENDP

; ============================================================
; MOVE_SNAKE - FIX: saltos largos convertidos a logica con JMP corto
; ============================================================
MOVE_SNAKE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV  AL, BYTE PTR [next_dir]
    MOV  BL, BYTE PTR [snake_dir]

    ; Verificar direccion opuesta - FIX: usar JMP intermedio para saltos largos
    CMP  AL, DIR_UP
    JNE  MS_CHECK_DOWN
    CMP  BL, DIR_DOWN
    JNE  MS_SET_DIR
    JMP  MS_KEEP_DIR

MS_CHECK_DOWN:
    CMP  AL, DIR_DOWN
    JNE  MS_CHECK_LEFT
    CMP  BL, DIR_UP
    JNE  MS_SET_DIR
    JMP  MS_KEEP_DIR

MS_CHECK_LEFT:
    CMP  AL, DIR_LEFT
    JNE  MS_CHECK_RIGHT
    CMP  BL, DIR_RIGHT
    JNE  MS_SET_DIR
    JMP  MS_KEEP_DIR

MS_CHECK_RIGHT:
    CMP  AL, DIR_RIGHT
    JNE  MS_SET_DIR
    CMP  BL, DIR_LEFT
    JNE  MS_SET_DIR
    JMP  MS_KEEP_DIR

MS_SET_DIR:
    MOV  BYTE PTR [snake_dir], AL
MS_KEEP_DIR:

    ; Borrar cola
    MOV  AX, WORD PTR [snake_len]
    DEC  AX
    MOV  SI, AX
    MOV  AL, BYTE PTR [snake_x + SI]
    ADD  AL, BOARD_X
    MOV  DL, AL
    MOV  AL, BYTE PTR [snake_y + SI]
    ADD  AL, BOARD_Y
    MOV  DH, AL
    MOV  BH, COLOR_BG
    CALL SET_CURSOR
    MOV  AL, ' '
    CALL PRINT_CHAR

    ; Desplazar segmentos
    MOV  CX, WORD PTR [snake_len]
    DEC  CX
    MOV  SI, CX

MS_SHIFT:
    MOV  AL, BYTE PTR [snake_x + SI - 1]
    MOV  BYTE PTR [snake_x + SI], AL
    MOV  AL, BYTE PTR [snake_y + SI - 1]
    MOV  BYTE PTR [snake_y + SI], AL
    DEC  SI
    LOOP MS_SHIFT

    ; Nueva cabeza
    MOV  AL, BYTE PTR [snake_x]
    MOV  AH, BYTE PTR [snake_y]

    MOV  BL, BYTE PTR [snake_dir]
    CMP  BL, DIR_UP
    JNE  MS_NOT_UP
    DEC  AH
    JMP  MS_NEW_HEAD
MS_NOT_UP:
    CMP  BL, DIR_DOWN
    JNE  MS_NOT_DOWN
    INC  AH
    JMP  MS_NEW_HEAD
MS_NOT_DOWN:
    CMP  BL, DIR_LEFT
    JNE  MS_NOT_LEFT
    DEC  AL
    JMP  MS_NEW_HEAD
MS_NOT_LEFT:
    INC  AL

MS_NEW_HEAD:
    MOV  BYTE PTR [snake_x], AL
    MOV  BYTE PTR [snake_y], AH

    ; Colision paredes
    CMP  AL, 0
    JL   MS_DEAD
    CMP  AL, BOARD_W - 1
    JG   MS_DEAD
    CMP  AH, 0
    JL   MS_DEAD
    CMP  AH, BOARD_H - 1
    JG   MS_DEAD

    ; Colision cuerpo
    MOV  CX, WORD PTR [snake_len]
    DEC  CX
    MOV  SI, 1
MS_SELF_CHECK:
    MOV  BL, BYTE PTR [snake_x + SI]
    MOV  BH, BYTE PTR [snake_y + SI]
    CMP  AL, BL
    JNE  MS_SELF_NEXT
    CMP  AH, BH
    JE   MS_DEAD
MS_SELF_NEXT:
    INC  SI
    LOOP MS_SELF_CHECK

    ; Colision obstaculos
    MOV  CH, 0
    MOV  CL, BYTE PTR [obs_count]
    MOV  SI, 0
MS_OBS_CHECK:
    PUSH CX
    MOV  BL, BYTE PTR [obs_x + SI]
    CMP  BL, 0FFh
    JE   MS_OBS_NEXT
    CMP  AL, BL
    JNE  MS_OBS_NEXT
    MOV  BL, BYTE PTR [obs_y + SI]
    CMP  AH, BL
    JE   MS_DEAD_POP
MS_OBS_NEXT:
    INC  SI
    POP  CX
    LOOP MS_OBS_CHECK
    JMP  MS_CHECK_FOOD

MS_DEAD_POP:
    POP  CX

MS_DEAD:
    MOV  BYTE PTR [game_state], 3
    JMP  MS_DONE

MS_CHECK_FOOD:
    MOV  BL, BYTE PTR [food_x]
    MOV  BH, BYTE PTR [food_y]
    CMP  AL, BL
    JNE  MS_DONE
    CMP  AH, BH
    JNE  MS_DONE

    ; Crecer
    MOV  AX, WORD PTR [snake_len]
    CMP  AX, MAX_LENGTH - 1
    JGE  MS_NO_GROW
    INC  WORD PTR [snake_len]
MS_NO_GROW:

    ; Puntaje
    MOV  AH, 0
    MOV  AL, BYTE PTR [level]
    MOV  BX, 10
    MUL  BX
    ADD  WORD PTR [score], AX

    MOV  AX, WORD PTR [score]
    CMP  AX, WORD PTR [hi_score]
    JBE  MS_NO_HI
    MOV  WORD PTR [hi_score], AX
MS_NO_HI:

    ; Nivel
    INC  BYTE PTR [apples_eaten]
    MOV  AL, BYTE PTR [apples_eaten]
    MOV  AH, 0
    MOV  BL, 5
    DIV  BL
    CMP  AH, 0
    JNE  MS_NO_LEVEL
    MOV  AL, BYTE PTR [level]
    CMP  AL, 9
    JGE  MS_NO_LEVEL
    INC  BYTE PTR [level]
    MOV  AL, BYTE PTR [speed_ticks]
    CMP  AL, 2
    JLE  MS_NO_LEVEL
    DEC  BYTE PTR [speed_ticks]
    CALL PLACE_OBSTACLES
    CALL DRAW_OBSTACLES
MS_NO_LEVEL:

    CALL PLACE_FOOD

MS_DONE:
    POP  DI
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
MOVE_SNAKE ENDP

; ============================================================
READ_KEY PROC
    PUSH AX

    MOV  AH, 01h
    INT  16h
    JZ   RK_DONE

    MOV  AH, 00h
    INT  16h
    MOV  BYTE PTR [last_ascii], AL
    MOV  BYTE PTR [last_scan], AH

    CMP  AH, KEY_UP
    JNE  RK_NOT_UP
    MOV  BYTE PTR [next_dir], DIR_UP
    JMP  RK_DONE
RK_NOT_UP:
    CMP  AH, KEY_DOWN
    JNE  RK_NOT_DOWN
    MOV  BYTE PTR [next_dir], DIR_DOWN
    JMP  RK_DONE
RK_NOT_DOWN:
    CMP  AH, KEY_LEFT
    JNE  RK_NOT_LEFT
    MOV  BYTE PTR [next_dir], DIR_LEFT
    JMP  RK_DONE
RK_NOT_LEFT:
    CMP  AH, KEY_RIGHT
    JNE  RK_NOT_RIGHT
    MOV  BYTE PTR [next_dir], DIR_RIGHT
    JMP  RK_DONE
RK_NOT_RIGHT:
    CMP  AH, KEY_P
    JNE  RK_NOT_P
    CMP  BYTE PTR [game_state], 1
    JNE  RK_DONE
    MOV  BYTE PTR [game_state], 2
    JMP  RK_DONE
RK_NOT_P:
    CMP  AH, KEY_ESC
    JNE  RK_DONE
    MOV  BYTE PTR [game_state], 3

RK_DONE:
    POP  AX
    RET
READ_KEY ENDP

; ============================================================
WAIT_KEY_BLOCKING PROC
    MOV  AH, 00h
    INT  16h
    MOV  BYTE PTR [last_ascii], AL
    MOV  BYTE PTR [last_scan], AH
    RET
WAIT_KEY_BLOCKING ENDP

; ============================================================
WAIT_KEY PROC
    MOV  AH, 00h
    INT  16h
    RET
WAIT_KEY ENDP

; ============================================================
WAIT_TICK PROC
    PUSH BX
    PUSH CX
    PUSH DX

    MOV  AH, 00h
    INT  1Ah

    MOV  AX, DX
    XOR  AX, CX

    MOV  BX, WORD PTR [last_tick]
    CMP  AX, BX
    JE   WT_NO_MOVE

    MOV  WORD PTR [last_tick], AX
    INC  BYTE PTR [tick_count]

    MOV  AL, BYTE PTR [tick_count]
    CMP  AL, BYTE PTR [speed_ticks]
    JB   WT_NO_MOVE

    MOV  BYTE PTR [tick_count], 0
    MOV  AX, 1
    JMP  WT_DONE

WT_NO_MOVE:
    MOV  AX, 0

WT_DONE:
    POP  DX
    POP  CX
    POP  BX
    RET
WAIT_TICK ENDP

; ============================================================
DRAW_GAMEOVER PROC
    PUSH AX
    PUSH BX
    PUSH DX

    MOV  DH, BOARD_Y + 7
    MOV  DL, BOARD_X + 12
    MOV  BH, COLOR_GAMEOVER
    CALL SET_CURSOR
    MOV  DX, OFFSET str_gameover
    MOV  AH, 09h
    INT  21h

    MOV  DH, BOARD_Y + 9
    MOV  DL, BOARD_X + 13
    MOV  BH, COLOR_SCORE
    CALL SET_CURSOR
    MOV  DX, OFFSET str_score_lbl
    MOV  AH, 09h
    INT  21h
    MOV  AX, WORD PTR [score]
    CALL PRINT_NUM

    MOV  DH, BOARD_Y + 11
    MOV  DL, BOARD_X + 13
    MOV  BH, COLOR_SCORE
    CALL SET_CURSOR
    MOV  DX, OFFSET str_hi_lbl
    MOV  AH, 09h
    INT  21h
    MOV  AX, WORD PTR [hi_score]
    CALL PRINT_NUM

    MOV  DH, BOARD_Y + 13
    MOV  DL, BOARD_X + 7
    MOV  BH, COLOR_INFO
    CALL SET_CURSOR
    MOV  DX, OFFSET str_restart
    MOV  AH, 09h
    INT  21h

    POP  DX
    POP  BX
    POP  AX
    RET
DRAW_GAMEOVER ENDP

; ============================================================
DRAW_PAUSED PROC
    PUSH AX
    PUSH BX
    PUSH DX

    MOV  DH, BOARD_Y + 9
    MOV  DL, BOARD_X + 11
    MOV  BH, COLOR_INFO
    CALL SET_CURSOR
    MOV  DX, OFFSET str_paused
    MOV  AH, 09h
    INT  21h

    POP  DX
    POP  BX
    POP  AX
    RET
DRAW_PAUSED ENDP

; ============================================================
SHOW_MENU PROC
    PUSH AX
    PUSH BX
    PUSH DX

    MOV  AH, 00h
    MOV  AL, 03h
    INT  10h

    MOV  DH, 8
    MOV  DL, 25
    MOV  BH, COLOR_TITLE
    CALL SET_CURSOR
    MOV  DX, OFFSET str_menu_title
    MOV  AH, 09h
    INT  21h

    MOV  DH, 11
    MOV  DL, 22
    MOV  BH, COLOR_INFO
    CALL SET_CURSOR
    MOV  DX, OFFSET str_menu_inst1
    MOV  AH, 09h
    INT  21h

    MOV  DH, 13
    MOV  DL, 22
    MOV  BH, COLOR_PANEL
    CALL SET_CURSOR
    MOV  DX, OFFSET str_menu_inst2
    MOV  AH, 09h
    INT  21h

    MOV  DH, 15
    MOV  DL, 22
    MOV  BH, COLOR_PANEL
    CALL SET_CURSOR
    MOV  DX, OFFSET str_menu_inst3
    MOV  AH, 09h
    INT  21h

    MOV  DH, 19
    MOV  DL, 18
    MOV  BH, COLOR_SCORE
    CALL SET_CURSOR
    MOV  DX, OFFSET str_menu_start
    MOV  AH, 09h
    INT  21h

    POP  DX
    POP  BX
    POP  AX
    RET
SHOW_MENU ENDP

; ============================================================
CHECK_HISCORE PROC
    PUSH AX
    MOV  AX, WORD PTR [score]
    CMP  AX, WORD PTR [hi_score]
    JBE  CH_DONE
    MOV  WORD PTR [hi_score], AX
CH_DONE:
    POP  AX
    RET
CHECK_HISCORE ENDP

; ============================================================
CHECK_FOOD_SNAKE PROC
    PUSH BX
    PUSH CX
    PUSH SI

    MOV  CX, WORD PTR [snake_len]
    MOV  SI, 0
CFS_LOOP:
    MOV  BL, BYTE PTR [snake_x + SI]
    CMP  BYTE PTR [food_x], BL
    JNE  CFS_NEXT
    MOV  BL, BYTE PTR [snake_y + SI]
    CMP  BYTE PTR [food_y], BL
    JE   CFS_HIT
CFS_NEXT:
    INC  SI
    LOOP CFS_LOOP
    MOV  AX, 0
    JMP  CFS_DONE
CFS_HIT:
    MOV  AX, 1
CFS_DONE:
    POP  SI
    POP  CX
    POP  BX
    RET
CHECK_FOOD_SNAKE ENDP

; ============================================================
CHECK_FOOD_OBS PROC
    PUSH BX
    PUSH CX
    PUSH SI

    MOV  CH, 0
    MOV  CL, BYTE PTR [obs_count]
    CMP  CX, 0
    JE   CFO_NO
    MOV  SI, 0
CFO_LOOP:
    MOV  BL, BYTE PTR [obs_x + SI]
    CMP  BL, 0FFh
    JE   CFO_NEXT
    CMP  BYTE PTR [food_x], BL
    JNE  CFO_NEXT
    MOV  BL, BYTE PTR [obs_y + SI]
    CMP  BYTE PTR [food_y], BL
    JE   CFO_HIT
CFO_NEXT:
    INC  SI
    LOOP CFO_LOOP
CFO_NO:
    MOV  AX, 0
    JMP  CFO_DONE
CFO_HIT:
    MOV  AX, 1
CFO_DONE:
    POP  SI
    POP  CX
    POP  BX
    RET
CHECK_FOOD_OBS ENDP

; ============================================================
RAND PROC
    PUSH BX
    PUSH DX

    MOV  AX, WORD PTR [rand_seed]
    MOV  BX, 25173          ; Multiplicador LCG que cabe en 16 bits
    MUL  BX                 ; DX:AX = seed * 25173 (solo usamos AX)
    ADD  AX, 13849          ; Incremento LCG
    MOV  WORD PTR [rand_seed], AX
    MOV  AL, AH
    XOR  AL, BYTE PTR [tick_count]

    POP  DX
    POP  BX
    RET
RAND ENDP

; ============================================================
SET_CURSOR PROC
    PUSH AX
    PUSH BX

    MOV  AH, 02h
    MOV  BH, 0
    INT  10h

    POP  BX
    POP  AX
    RET
SET_CURSOR ENDP

; ============================================================
PRINT_CHAR PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    PUSH BX
    MOV  AH, 03h
    MOV  BH, 0
    INT  10h
    POP  BX

    MOV  AH, 09h
    MOV  BL, BH
    MOV  BH, 0
    MOV  CX, 1
    INT  10h

    INC  DL
    MOV  AH, 02h
    MOV  BH, 0
    INT  10h

    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
PRINT_CHAR ENDP

; ============================================================
; PRINT_NUM - FIX: logica de conversion decimal corregida
; ============================================================
PRINT_NUM PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    ; Limpiar buffer
    MOV  SI, 0
PN_CLR:
    MOV  BYTE PTR [num_buf + SI], ' '
    INC  SI
    CMP  SI, 5
    JB   PN_CLR

    MOV  SI, 4
    MOV  BX, 10
    CMP  AX, 0
    JNE  PN_CONVERT
    MOV  BYTE PTR [num_buf + 4], '0'
    JMP  PN_PRINT

PN_CONVERT:
    CMP  AX, 0
    JE   PN_PRINT
    MOV  DX, 0
    DIV  BX                         ; AX = cociente, DX = resto
    ADD  DL, '0'
    MOV  BYTE PTR [num_buf + SI], DL
    DEC  SI
    JMP  PN_CONVERT

PN_PRINT:
    MOV  DX, OFFSET num_buf
    MOV  AH, 09h
    INT  21h

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
PRINT_NUM ENDP

END MAIN