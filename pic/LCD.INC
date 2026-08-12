;	--------------------------------------------------
;	DESCRIPCION: Rutina para manejar una Pantalla LCD 16x2
;
;	FECHA: 01-02-15							Yoel Pire
;	--------------------------------------------------

; Rutina:	CONFIGURAR_LCD	;Configura la LCD
;				ENTRADA: 
;				SALIDAS:


; Rutina:	LCD_DATO		;Envia un caracter a la LCD
;				ENTRADA: W	El caracter debe estar en ASCII 
;				SALIDAS: Pantalla LCD

; Rutina:	LCD_CONTROL		;Envia un parametro de control a la LCD
;				ENTRADA: W	el valor del control debe ser numerico
;				SALIDAS: Pantalla LCD


; Rutina:	CLEAR_DISPLAY	;Borra la pantalla LCD y pone el cursor en linea 1 (posicion 80H)
;				ENTRADA:
;				SALIDAS: Pantalla LCD


; Rutina:	LCD_LINEA_1		;pone el cursor en la primera posicion de la linea 1 (posicion 80H)
;				ENTRADA:
;				SALIDAS: Pantalla LCD


; Rutina:	LCD_LINEA_2	;pone el cursor en la primera posicion de la linea 2 (posicion 0C0H)
;				ENTRADA:
;				SALIDAS: Pantalla LCD
	
	CBLOCK
	DATO_LCD, CONT_C
	ENDC

	#DEFINE	RS	LATE,1
	#DEFINE	EN	LATE,0
	#DEFINE	BD	LATB

LCD_CONTROL
	BCF		RS
	GOTO	LCD_ENVIAR

LCD_DATO
	BSF		RS

LCD_ENVIAR
	MOVWF	DATO_LCD
	SWAPF	DATO_LCD
	MOVLW	B'11110000'
	ANDWF	BD,F
	MOVF	DATO_LCD,W
	ANDLW	B'00001111'
	IORWF	BD,F
	NOP
	NOP
	BSF		EN
	CALL	RETARDO_1MS
	BCF		EN
	CALL	RETARDO_3MS	
	SWAPF	DATO_LCD,F
	MOVLW	B'11110000'
	ANDWF	BD,F
	MOVF	DATO_LCD,W
	ANDLW	B'00001111'
	IORWF	BD,F
	NOP
	NOP
	BSF		EN
	CALL	RETARDO_1MS
	BCF		EN
	CALL	RETARDO_3MS	
	CLRF	BD
	RETURN

CONFIGURAR_LCD
	MOVLW	02H
	CALL	LCD_CONTROL
	MOVLW	28H
	CALL	LCD_CONTROL
	MOVLW	0CH
	CALL	LCD_CONTROL
	MOVLW	06H
	CALL	LCD_CONTROL
	MOVLW	14H
	CALL	LCD_CONTROL
	MOVLW	01H
	CALL	LCD_CONTROL
	RETURN
	
CLEAR_DISPLAY
	MOVLW	01H
	CALL	LCD_CONTROL
	RETURN
	
CLEAR_LINEA_2
    CALL    LCD_LINEA_2
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    MOVLW   ' '
    CALL    LCD_DATO
    CALL    LCD_LINEA_2
    RETURN

LCD_LINEA_1
	MOVLW	80H	
	CALL	LCD_CONTROL
	RETURN

LCD_LINEA_2
	MOVLW	0C0H	
	CALL	LCD_CONTROL
	RETURN
	
LCD_LINEA_3
	MOVLW	.17		
	SUBWF	CONT_C,W 	
	ADDLW	0C0H			
	CALL	LCD_CONTROL		
	RETURN
	
LCD_LINEA_4
	MOVLW	0CEH	
	CALL	LCD_CONTROL
	RETURN	