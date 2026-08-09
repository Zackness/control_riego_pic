# Control riego PIC (Flutter + PIC18F4550 + HC-05)

App Android para estudiantes: muestra **temperatura**, **humedad** y **nivel del tanque**, y controla **llenar / vaciar** (bomba) por Bluetooth clásico HC-05.

Firmware del PIC en la carpeta [`pic/`](pic/).

## Requisitos

- Flutter 3.x
- Teléfono Android con Bluetooth clásico (el HC-05 **no** es BLE)
- PIC18F4550 + HC-05 a **9600 baudios**, cristal 20 MHz (como en el ASM)

## Cómo usar la app

1. Empareja el HC-05 en Ajustes del teléfono (PIN habitual `1234` o `0000`).
2. Abre la app, concede permisos de Bluetooth.
3. Selecciona el HC-05 en la lista y pulsa **Conectar**.
4. Verás los valores que envía el PIC y podrás usar **Llenar** / **Vaciar**.

```bash
cd control_riego_pic
flutter pub get
flutter run
```

## Protocolo serie (9600 8N1)

### PIC → App

| Trama | Significado |
|-------|-------------|
| `T` + 3 dígitos ASCII | Temperatura (valor ADC convertido) |
| `H` + 3 dígitos ASCII | Humedad (YL-69) |
| `N` + 3 dígitos ASCII | Nivel tanque (cm, ultrasonido) |
| `L` | Tanque OK para regar |
| `V` | Tanque vacío (no regar) |

Ejemplo: `T025H180N012`

### App → PIC

| Byte | Acción |
|------|--------|
| `B` | Encender bomba (llenar / regar) — RB0 |
| `A` | Apagar bomba (parar / vaciar control) — RB0 |

## Firmware PIC (`pic/`)

| Archivo | Rol |
|---------|-----|
| `Proyecto.ASM` | Programa principal |
| `ULTRASONICO.INC` | Medición de nivel |
| `UDC.INC` | Conversión binario → ASCII |
| `LCD.INC` | LCD (si se usa en hardware) |
| `RETARDOS_20MHZ.INC` | Retardos a 20 MHz |
| `Proyecto.HEX` | Hex compilado |

En `Proyecto.ASM` las rutinas `CONVERTIR_*_UDC` envían los 3 dígitos ASCII por USART (Bluetooth), no solo a la LCD.

## Hardware (resumen del ASM)

- **LM35** → AN0 (temperatura)
- **YL-69** → AN1 (humedad)
- **Ultrasonido** → Trigger RA3, Echo RA4
- **Bomba** → RB0
- **Ventilador** → RB1 (automático por temperatura)
- **HC-05** → RC6 TX / RC7 RX del PIC
