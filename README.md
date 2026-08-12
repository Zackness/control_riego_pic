# Control de riego con PIC18F4550

Proyecto de la materia **Microcontroladores** de **Ingeniería Mecatrónica**, **UNEXPO Núcleo Carora**.

Sistema académico de **control de riego y tanque**: un microcontrolador PIC mide temperatura, humedad y nivel de agua; una app Android se conecta por Bluetooth clásico y permite **llenar** o **detener** la bomba.

Este repositorio es **software libre / código abierto** (licencia MIT). Puedes verlo, copiarlo, estudiarlo y modificarlo con libertad.

---

## Universidad y créditos

**Universidad Nacional Experimental Politécnica “Antonio José de Sucre” (UNEXPO)**  
**Núcleo Carora** · Carrera: **Ingeniería Mecatrónica** · Materia: **Microcontroladores**  
Sección 1 · Profesor: **Ing. Yoel Pire** · Agosto 2026

| Rol | Personas |
|-----|----------|
| Programación del PIC (ensamblador) | **Otto Rojas**, **María Franco**, **Julio Gaitan**, **Hector Ramos** |
| Interfaz gráfica (app Android / Flutter) | **[Zackness](https://github.com/Zackness)** |

El firmware en `pic/` es el trabajo del equipo de microcontroladores. La app en `lib/` es la interfaz gráfica: se adaptó al protocolo real del PIC (comandos `B`/`A` y tramas `T`/`H`/`N`) en lugar de imponer otro contrato.

---

## ¿Qué resuelve?

- Leer **temperatura** (LM35), **humedad del suelo** (YL-69) y **nivel del tanque** (ultrasonido HC-SR04).
- Encender o apagar la **bomba** desde el teléfono (`B` = llenar / ON, `A` = detener / OFF).
- Mostrar en pantalla si hay agua suficiente para regar (umbral del firmware: **20 cm**).
- Un QR no aplica aquí: el enlace es **Bluetooth SPP** con el módulo **HC-05**.

---

## Componentes de hardware

| Componente | Función | Conexión típica en este proyecto |
|------------|---------|----------------------------------|
| **PIC18F4550** | Cerebro del sistema (ensamblador) | Cristal **20 MHz** |
| **HC-05** | Bluetooth clásico SPP, 9600 8N1 | USART: **RC6 TX**, **RC7 RX** |
| **LM35** | Temperatura ambiente | **RA0 / AN0** |
| **YL-69** | Humedad del suelo | **RA1 / AN1** |
| **HC-SR04** | Nivel del tanque (cm) | **RA3 TRIGGER**, **RA4 ECHO** |
| **LCD** | Visualización local en el prototipo | Según `LCD.INC` |
| **Bomba** (relé / driver) | Llenado / riego | **RB0** |
| **Ventilador** | Se activa con temperatura alta (~26 °C en Proyecto-4) | **RB1** |
| Teléfono Android | Interfaz gráfica | Emparejar HC-05 (PIN `1234` o `0000`) |

```text
  [LM35]──AN0┐
  [YL-69]─AN1┤
  [HC-SR04]──RA3/RA4──► PIC18F4550 ──USART 9600──► HC-05 ──BT SPP──► App Flutter
                         │
                    RB0 bomba
                    RB1 ventilador
                    LCD
```

---

## Software

| Capa | Tecnología |
|------|------------|
| Firmware | Ensamblador PIC18 (`Proyecto-4.ASM` y variantes) |
| App | Flutter 3 / Dart, Material, Android |
| Bluetooth | `flutter_bluetooth_serial_plus` (SPP clásico, no BLE) |
| Permisos Android | `permission_handler` |

La app **no habla con el hardware directo**: solo envía y recibe bytes por el puerto serie Bluetooth, igual que el PIC espera en `RECIBIR_DATO` / `ENVIAR_DATOS_BT`.

---

## Protocolo App ↔ PIC

Un solo byte ASCII **sin** CR/LF.

### Teléfono → PIC

| Byte | Hex | Acción |
|------|-----|--------|
| `B` | `0x42` | Bomba ON (llenar / comenzar) |
| `A` | `0x41` | Bomba OFF (detener) |

### PIC → teléfono (Proyecto-4)

Trama tipo `TdddH…Nddd#`

| Campo | Significado |
|-------|-------------|
| `T` + 3 dígitos | Temperatura en **°C** (`TEMP_CAD` = ADC / 5) |
| `H` + letra | Humedad: `P` Baja, `M` Media, `O` Alta (rangos YL-69) |
| `N` + 3 dígitos | Nivel ultrasonido en **cm** |
| `#` | Fin de trama |
| `L` / `V` | Hay agua / no se puede regar |

**Umbral de tanque (Proyecto-3/4):** si `NIVEL_TANQUE > 20` cm se considera vacío; `≤ 20` cm hay agua. La app bloquea **Llenar** cuando los cm superan ese umbral.

Evolución del firmware (archivos del equipo, para estudio):

| Archivo | Notas |
|---------|--------|
| `pic/Proyecto.ASM` | Base; dígitos de sensores van a LCD |
| `pic/Proyecto-2.ASM` / `.HEX` | Envía `TdddHdddNddd#` por Bluetooth |
| `pic/Proyecto-3.ASM` | Humedad por letras P/M/O; umbral 20 cm |
| `pic/Proyecto-4.ASM` | Conversión a °C en `TEMP_CAD` |

Para grabar el PIC se usa el `.HEX` correspondiente (p. ej. recompilar `Proyecto-4.ASM`).

---

## Cómo probar la app

Requisitos: Flutter 3.x, un Android con Bluetooth clásico, el PIC ya grabado y el HC-05 emparejado.

```bash
git clone https://github.com/Zackness/control_riego_pic.git
cd control_riego_pic
flutter pub get
flutter run
```

1. Empareja el **HC-05** en Ajustes de Android.
2. Abre la app → **Conectar**.
3. **Llenar** envía `B`; **Detener** envía `A`.
4. La pantalla muestra temperatura (°C), humedad (Baja/Media/Alta) y nivel (cm).

---

## Estructura del repositorio

```text
lib/                 Interfaz gráfica Flutter (Zackness)
  main.dart
  servicio_bluetooth.dart
  protocolo_pic.dart
pic/                 Firmware ensamblador (equipo UNEXPO)
  Proyecto-4.ASM     Versión de estudio recomendada
  LCD.INC, UDC.INC, ULTRASONICO.INC, RETARDOS_20MHZ.INC
android/             Empaquetado Android (id: edu.unexpo.control_riego_pic)
```

---

## Licencia

[MIT](./LICENSE) — software libre y de código abierto. Úsalo para aprender, documentar prácticas de laboratorio o continuar el prototipo.

Sin garantía: es un proyecto académico de laboratorio, no un producto industrial.
