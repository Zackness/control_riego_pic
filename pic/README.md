# Firmware PIC18F4550

Código en ensamblador del equipo de laboratorio de **Microcontroladores**, **Ingeniería Mecatrónica**, **UNEXPO Núcleo Carora** (sección 1, prof. Ing. Yoel Pire).

**Autores:** Otto Rojas, María Franco, Julio Gaitan, Hector Ramos.

| Archivo | Rol |
|---------|-----|
| `Proyecto.ASM` | Programa base |
| `Proyecto-2.ASM` / `.HEX` | Trama BT `TdddHdddNddd#` |
| `Proyecto-3.ASM` | Humedad P/M/O; umbral tanque 20 cm |
| `Proyecto-4.ASM` | Temperatura en °C (`TEMP_CAD`) |
| `ULTRASONICO.INC` | Nivel HC-SR04 |
| `UDC.INC` | Binario → ASCII |
| `LCD.INC` | LCD |
| `RETARDOS_20MHZ.INC` | Retardos @ 20 MHz |

## Protocolo que entiende la app Flutter

| Byte | Significado |
|------|-------------|
| `B` | Comenzar / llenar (app → PIC) |
| `A` | Detener (app → PIC) |
| `T` + 3 dígitos | Temperatura °C |
| `H` + `P`/`M`/`O` | Humedad Baja / Media / Alta |
| `N` + 3 dígitos | Nivel (cm) |
| `L` | Hay agua para regar |
| `V` | No se puede regar |
| `#` | Fin de trama |

En `Proyecto.ASM`, `CONVERTIR_*_UDC` manda los dígitos a la **LCD**; por USART suelen salir solo letras.  
`Proyecto-2` en adelante envía los valores por Bluetooth (lo que la app necesita para mostrar números).
