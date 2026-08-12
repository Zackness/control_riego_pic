;           Proyecto:
;		
;				Integrantes:
;				Otto Rojas
;				María Franco
;				Julio Gaitan
;				Hector Ramos
;			Sección:1
;			Prof. Ing. Yoel Pire
;			Fecha: 04/08/2026
;-----------------------------------------------------------------------------------------------------;
	LIST P=18F4550 
	INCLUDE P18F4550.INC 
	
	CONFIG FOSC=HS, MCLRE=ON, PWRT=ON, BOR=OFF, XINST=OFF, LVP=OFF, WDT=OFF, PBADEN=OFF, DEBUG=OFF
;-----------------------------------------------------------------------------------------------------;
	ORG 00H
	GOTO INICIO
	ORG 08H
	GOTO ATENDER_INTERRUPCION_H
	ORG 18H
	GOTO INICIO
;-----------------------------------------------------------------------------------------------------;
INICIO
	CALL CONFIGURAR_PUERTOS
	CALL CONFIGURAR_INTERRUPCION
	CALL CONFIGURAR_USART
	CLRF BANDERA_ULTRA
	CLRF BANDERA_CANAL	
	CALL CONFIGURAR_CAD_CANAL_0
	GOTO PROGRAMA
;-----------------------------------------------------------------------------------------------------;
	CBLOCK 00H
	W_TEMP, BSR_TEMP, STATUS_TEMP, RESULTADO_L, RESULTADO_H, DATO_TX, DATO_RX, TEMP_LM35, HUM_YL_69, BANDERA_ULTRA, BANDERA_CANAL
	ENDC
;-----------------------------------------------------------------------------------------------------;
	#DEFINE BOMBA PORTB,0
	#DEFINE VENTILADOR PORTB,1
;-----------------------------------------------------------------------------------------------------;

CONFIGURAR_PUERTOS
	MOVLW 	B'00001101'
	MOVWF 	ADCON1 ; Pin AN0-AN1 analógico
	MOVLW 	07H
	MOVWF 	CMCON	; Se deshabilitan los comparadores
	
	CLRF 	LATA
	CLRF 	PORTA
	MOVLW 	B'00110111'   ; RA0 Entrada analógica para el LM35, RA1 Entrada analógica para el YL-69, RA3 TRIGGER y RA4 ECHO 
	MOVWF	TRISA 
	
	CLRF 	LATB
	CLRF 	PORTB
	MOVLW 	B'00000000'  ;  RB0 salida de la bomba, RB1 salida al ventilador
	MOVWF 	TRISB
	
	CLRF 	LATC
	CLRF 	PORTC
	MOVLW 	B'10000000'; RC7 RX y RC6 TX 
	MOVWF	TRISC
	
	CLRF 	LATD
	CLRF 	PORTD
	MOVLW	B'00000000'; Puerto D no se utiliza
	MOVWF	TRISD
	
	CLRF	LATE
	CLRF	PORTE
	MOVLW	B'11111100'; Puerto E no se utiliza
	MOVWF	TRISE
	RETURN
;-----------------------------------------------------------------------------------------------------;
CONFIGURAR_INTERRUPCION
	BSF		RCON, IPEN   ; Se habilitan las prioridades
	BSF		PIE1, ADIE	; Se habilitan las interrupciones del módulo CAD
	BCF		PIR1, ADIF  ; Se limpian las banderas 
	BSF		IPR1, ADIP	; Se habilita alta prioridad
	BSF		PIE1,RCIE	;Se habilitan las interrupciones por recepción USART
	BSF		INTCON,GIE   ;Se habilitan a interrupciones globales
	BSF		INTCON,PEIE   ;  Se habilitan las interrupcione perifericas 
	RETURN
;-----------------------------------------------------------------------------------------------------;
CONFIGURAR_USART
	MOVLW	.129 ; se cargar con 129 para generar una velocidad de 9600 baudios, segun los calculos para un cristal de 20MHz
	MOVWF	SPBRG
	MOVLW	B'00100100'; transmision de 8 bit (Bit 6), habilitar la transmision (bit 5), modo asincrono (bit 4), para mantener un 0 por mas tiempo (bit 3)
	MOVWF	TXSTA		; para alta velocidad (bit 2)
	MOVLW	B'10010000'  ; habilitar el puerto serial (bit 7), seleccion recepcion de 8 bit (bit 6), habilitar la recepcion (bit 4)
	MOVWF	RCSTA
	MOVLW	B'00000000' ; el bit 5(0), rx no invertido, el bit4(0) tx no invertido,el bit5(0) 
	MOVWF	BAUDCON ;8bit generacion de baudio, el bit 1(0)no monitoreado, el bit 0(0)medicion de la velocidad en baudios deshabilitada
	RETURN
;-----------------------------------------------------------------------------------------------------;
CONFIGURAR_CAD_CANAL_0
	MOVLW	B'00000001'; Canal an0 analogico, encender convertidor analógico
	MOVWF	ADCON0
	MOVLW	B'00010101' ; Justificado a la derecha, tiempo automatico de TAD 16, y reloj de fosc/16 
	MOVWF	ADCON2
	RETURN
;-----------------------------------------------------------------------------------------------------;
CONFIGURAR_CAD_CANAL_1
	MOVLW	B'00000101'; Canal an1 analogico, encender convertidor analógico
	MOVWF	ADCON0
	MOVLW	B'00010101' ; Justificado a la derecha, tiempo automatico de TAD 16, y reloj de fosc/16 
	MOVWF	ADCON2
	RETURN
;-----------------------------------------------------------------------------------------------------;
ATENDER_INTERRUPCION_H
	BCF		INTCON, GIE  ; Se deshabilitan las interrupciones globales
	MOVFF	W, W_TEMP	; se guarda contexto
	MOVFF	BSR, BSR_TEMP
	MOVFF	STATUS, STATUS_TEMP
	
	BTFSC	PIR1, ADIF	; Se testea la bandera del convertidor analógico para verificar si se produjo una interrupción
	CALL	ATENDER_CAD
	BTFSC	PIR1,RCIF   ; Se testea la bandera de recepción del EUSART, de ponerse a 1 se recibe el dato
	CALL	RECIBIR_DATO
	GOTO	SALIR_INTERRUPCION
;-----------------------------------------------------------------------------------------------------;
SALIR_INTERRUPCION
	MOVF	W_TEMP,W  ;Se restablece el contexto
	MOVFF	BSR_TEMP, BSR
	MOVFF	STATUS_TEMP, STATUS
	BSF		INTCON, GIE ;  Se habilitan las interrupcione globales 
	RETFIE
;-----------------------------------------------------------------------------------------------------;
ATENDER_CAD	
	BCF		PIR1,ADIF      ; Se limpia la bandera del convertidor digital analógico
	MOVLW	.0
	CPFSGT	BANDERA_CANAL
	BRA		GUARDAR_LM35	
	BRA		GUARDAR_HUM
;-----------------------------------------------------------------------------------------------------;
GUARDAR_LM35
	MOVFF	ADRESH, TEMP_LM35	; Se guarda el resultado del LM35
	MOVLW	.1
	MOVWF	BANDERA_CANAL		; Se pone la bander a 1 para que la siguiente conversion sea del sensor de temperatura
	CALL	CONFIGURAR_CAD_CANAL_1
	BRA		SALIR_INTERRUPCION
;-----------------------------------------------------------------------------------------------------;
GUARDAR_HUM
	MOVFF	ADRESH, HUM_YL_69	; Se guarda el resultado del YL-69
	MOVLW	.0
	MOVWF	BANDERA_CANAL		; Se pone la bandera en 0, para que la siguiente conversion sea del LM35
	CALL	CONFIGURAR_CAD_CANAL_0
	BRA		SALIR_INTERRUPCION
;-----------------------------------------------------------------------------------------------------;
RECIBIR_DATO
	 BTFSS PIR1,RCIF   ; Se testea la bandera de recepción del EUSART, es 1 cuando el registro RCREG contiene dato recibido
	 GOTO RECIBIR_DATO ; Si no hay un dato se mantiene en un buble hasta que llegue un dato
	 MOVF RCREG,W  ; el dato es guardado RCREG, por tanto es movido a w para ser procesado
	 MOVWF DATO_RX  ; se mueve W a un registro auxiliar recibir
	 BCF PIR1,RCIF  ; Se limpia la bandera de recepcion del EUSART
	  
	 MOVLW	'B'			; 'B' = comando "encender bomba" desde la app
	 CPFSEQ	DATO_RX
	 BRA	APAGAR_BOMBA
	 BSF	BOMBA
	 BRA	FIN_RECIBIR_DATO
	 
APAGAR_BOMBA
	 MOVLW	'A'			; 'A' = comando "apagar bomba" desde la app
	 CPFSEQ	DATO_RX
	 BRA	FIN_RECIBIR_DATO
	 BCF	BOMBA
	 
FIN_RECIBIR_DATO
	 RETURN
 ;-----------------------------------------------------------------------------------------------------;
ENVIAR_DATO
	 BTFSS PIR1,TXIF ; Bandera de transmisión del EUSART. Vale 1 cuando TXREG está vacío
	 GOTO ENVIAR_DATO ; si la bandera esta en 0 se mantiene en un bucle esperando hasta que se encuentre vacio
	 MOVWF TXREG    ; Se mueve W al registro TXREG para lograr enviar el dato, esta linea se ejecuta cuando la bandera se encuentra en 1
	 CALL RETARDO_5MS
	 RETURN
  ;-----------------------------------------------------------------------------------------------------;
VERIFICAR_ERROR_DE_OVERRUN
	 BTFSS RCSTA,OERR  ; Testea el bit OERR para saber si ocurrió un error
	 RETURN
	 BCF RCSTA,CREN  ; De ocurrir el error, se pone a cero el bit CREN, el receptor se desactiva.
	 BCF RCSTA,OERR  ; Se pone el bit OERR en cero 
	 BSF RCSTA,CREN  ; Se activa el receptor
	 RETURN
;-----------------------------------------------------------------------------------------------------;
EVALUAR_TEMPERATURA
	MOVLW	.128
	CPFSGT	TEMP_LM35
	BCF		VENTILADOR
	BSF		VENTILADOR
	RETURN
;-----------------------------------------------------------------------------------------------------;
EVALUAR_RIEGO
	MOVLW	.250
	CPFSGT	HUM_YL_69				; Si HUM_YL_69 < UMBRAL, NO salta -> humedad baja
	BRA		HUMEDAD_ALTA		; Si HUM_YL_69 >= UMBRAL, salta -> humedad alta

	; --- Humedad baja: se necesita regar, se valida el tanque primero ---
	MOVLW	.11
	CPFSGT	NIVEL_TANQUE		; Si NIVEL_TANQUE > UMBRAL, salta -> tanque vacio
	BRA		TANQUE_LLENO_REGAR
	BRA		TANQUE_VACIO_NO_REGAR

TANQUE_LLENO_REGAR
	BSF		BOMBA
	MOVLW	'L'					; 'L' = tanque lleno, se procede a regar
	CALL	ENVIAR_DATO
	RETURN

TANQUE_VACIO_NO_REGAR
	BCF		BOMBA
	MOVLW	'V'					; 'V' = tanque vacio, no se puede regar
	CALL	ENVIAR_DATO
	RETURN

HUMEDAD_ALTA
	BCF		BOMBA
	RETURN
	
;-----------------------------------------------------------------------------------------------------;
ENVIAR_DATOS_BT
	MOVLW	'T'
	CALL	ENVIAR_DATO
	MOVF	TEMP_LM35,W
	CALL	CONVERTIR_TEMP_UDC
	CALL	ENVIAR_DATO

	MOVLW	'H'
	CALL	ENVIAR_DATO
	MOVF	HUM_YL_69,W
	CALL	CONVERTIR_HUM_UDC
	CALL	ENVIAR_DATO

	MOVLW	'N'
	CALL	ENVIAR_DATO
	MOVF	NIVEL_TANQUE,W
	CALL	CONVERTIR_NIVEL_UDC
	CALL	ENVIAR_DATO
	RETURN	
;-----------------------------------------------------------------------------------------------------;
CONVERTIR_TEMP_UDC
	CALL	BIN_BCD_ASCII_8_BIT
    MOVF    CENTENA,W						
    CALL    LCD_DATO
    MOVF    DECENA,W
    CALL    LCD_DATO
    MOVF    UNIDAD,W
	MOVLW 'C'
	MOVLW '°'
	RETURN
;-----------------------------------------------------------------------------------------------------;
CONVERTIR_HUM_UDC
	CALL	BIN_BCD_ASCII_8_BIT
    MOVF    CENTENA,W						
    CALL    LCD_DATO
    MOVF    DECENA,W
    CALL    LCD_DATO
    MOVF    UNIDAD,W
	MOVLW '%'
	RETURN
;-----------------------------------------------------------------------------------------------------;
CONVERTIR_NIVEL_UDC
	CALL	BIN_BCD_ASCII_8_BIT
    MOVF    CENTENA,W						
    CALL    LCD_DATO
    MOVF    DECENA,W
    CALL    LCD_DATO
    MOVF    UNIDAD,W
	MOVLW 'c'
	MOVLW 'm'
	RETURN
;-----------------------------------------------------------------------------------------------------;
PROGRAMA
	BSF		ADCON0,GO/DONE	; Se inicia la conversion analógica
	CALL	MEDICION_ULTRA		; Mide el tanque, deja resultado en NIVEL_TANQUE
	CALL	EVALUAR_TEMPERATURA	; Ventilador on/off segun temperatura
	CALL	EVALUAR_RIEGO		; Bomba on/off segun humedad, validando tanque
	CALL	ENVIAR_DATOS_BT		; Envia T, H, N por bluetooth
	CALL	RETARDO_100MS
	GOTO PROGRAMA
;-----------------------------------------------------------------------------------------------------;	
	INCLUDE RETARDOS_20MHZ.INC
	INCLUDE LCD.INC
	INCLUDE ULTRASONICO.INC
	END		 