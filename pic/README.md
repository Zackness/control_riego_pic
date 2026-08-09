# Firmware PIC18F4550 — Control riego / tanque

Archivos originales del equipo (Otto Rojas, María Franco, Julio Gaitan, Hector Ramos)
más ajuste de transmisión Bluetooth para la app Flutter.

## Archivos

| Archivo | Rol |
|---------|-----|
| `Proyecto.ASM` | Programa principal, USART, CAD, lógica riego/temp |
| `ULTRASONICO.INC` | Medición HC-SR04 → `NIVEL_TANQUE` |
| `UDC.INC` | Binario → BCD/ASCII |
| `LCD.INC` | Driver LCD (si se usa pantalla) |
| `RETARDOS_20MHZ.INC` | Retardos @ 20 MHz |

## Comunicación con la app

Ver `../README.md` sección **Protocolo HC-05**.

Rutinas clave en `Proyecto.ASM`:

- `RECIBIR_DATO` — comandos `B` / `A`
- `ENVIAR_DATOS_BT` + `ENVIAR_VALOR_ASCII` — trama `TdddHdddNddd`
- `EVALUAR_RIEGO` — puede emitir `L` o `V`
