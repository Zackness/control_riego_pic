;---------------------------------------------------------
; DESCRIPCION: Rutinas de conversion 8bit y 16bit			 
; FECHA: 01-02-15						Yoel Pire
;---------------------------------------------------------
	CBLOCK
	DECENAMIL,UNIDADMIL,CENTENA,DECENA,UNIDAD,NUM_H,NUM_L
	ENDC
;---------------------------------------------------------
; Convierte un numero de 8bit a ASCII
; ENTRADA: W
; SALIDAS: CENTENA,DECENA,UNIDAD
;---------------------------------------------------------
BIN_BCD_ASCII_8_BIT
	MOVWF	UNIDAD
	CLRF	DECENA
	CLRF	CENTENA
	MOVLW	.100
WD	SUBWF	UNIDAD,F
	BTFSS	STATUS,C
	BRA		DR ;+3
	INCF	CENTENA,F
	BRA		WD ;-4
DR	ADDWF	UNIDAD,F
	MOVLW	.10
WW	SUBWF	UNIDAD,F
	BTFSS	STATUS,C
	BRA		DD ;+3
	INCF	DECENA,F
	BRA		WW ;-4
DD	ADDWF	UNIDAD,F
	MOVLW	30H
	ADDWF	CENTENA,F
	ADDWF	DECENA,F
	ADDWF	UNIDAD,F
	RETURN
;---------------------------------------------------------
; La logica principal de la siguiente libreria fue tomada de:
; #############################################################################
; #                                                                           #
; #    PRÁCTICA N°3: FRECUENCÍMETRO CON DISPLAYS MULTIPLEXADOS                #
; #    Ejercicio hecho en ielos vl                                            #
; #    ALUMNOS: Victor Vargas, Emmanuel Gutierrez, Jose Torres                #
; #    PROFESOR: ING. Yoel Pire                                               #
; #    FECHA CREACION: 22-06-25                                               #
; #    FECHA (ult. revisión): 27-06-2025                                      #
; #                                                                           #
; #    MEJORADA POR: Prof. Yoel Pire 	                     				  #
; #    				 YPIRE@UNEXPO.EDU.VE        	                          #
; #    				 31-07-25       	  				                      #
; #                                                                           #
; #############################################################################
;---------------------------------------------------------
; Convierte un numero de 16bit a ASCII
; ENTRADA: NUM_H Para el byte alto
;		   NUM_L Para el byte bajo
; SALIDAS: DECENAMIL,UNIDADMIL,CENTENA,DECENA,UNIDAD
;---------------------------------------------------------
BIN_BCD_ASCII_16_BIT
    CLRF DECENAMIL
    CLRF UNIDADMIL
    CLRF CENTENA
    CLRF DECENA
    CLRF UNIDAD
CALCULAR_CENTENA
    MOVLW	.100
    SUBWF	NUM_L,F
    BTFSC	STATUS,C
	GOTO	AJUSTAR
 	DECF	NUM_H,F
	BTFSS	STATUS,C
    BRA		FIN_CENTENA
AJUSTAR
	INCF	CENTENA, F
	MOVLW	.10
	SUBWF	CENTENA,W
	BTFSS	STATUS,C
    BRA		CALCULAR_CENTENA
	INCF	UNIDADMIL,F	
	CLRF	CENTENA
	MOVLW	.10
	SUBWF	UNIDADMIL,W
	BTFSS	STATUS,C
    BRA		CALCULAR_CENTENA
	INCF	DECENAMIL,F	
	CLRF	UNIDADMIL
    BRA		CALCULAR_CENTENA
FIN_CENTENA
    MOVLW	.100
    ADDWF	NUM_L,F
    BTFSC	STATUS,C
    INCF	NUM_H,F
CALCULAR_DECENAS
    MOVLW	.10
    SUBWF	NUM_L,F
    BTFSS	STATUS,C
    BRA		FIN_DECENA
    INCF	DECENA,F
    BRA		CALCULAR_DECENAS
FIN_DECENA
    ADDWF	NUM_L,W
    MOVWF	UNIDAD
	;MOVLW	30H
	;ADDWF	DECENAMIL,F
	;ADDWF	UNIDADMIL,F
	;ADDWF	CENTENA,F
	;ADDWF	DECENA,F
	;ADDWF	UNIDAD,F
	RETURN
;---------------------------------------------------------