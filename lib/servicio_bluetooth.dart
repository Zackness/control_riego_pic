import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'protocolo_pic.dart';

enum EstadoBt { desconectado, buscando, conectando, conectado, error }

class ServicioBluetooth {
  final FlutterBluetoothSerial _bt = FlutterBluetoothSerial.instance;
  final ParserBluetoothPic _parser = ParserBluetoothPic();

  BluetoothConnection? _conexion;
  StreamSubscription<Uint8List>? _subRx;

  final _estadoCtrl = StreamController<EstadoBt>.broadcast();
  final _lecturaCtrl = StreamController<LecturaSensores>.broadcast();
  final _logCtrl = StreamController<String>.broadcast();
  final _terminalCtrl = StreamController<String>.broadcast();

  final List<String> _terminal = [];
  static const int _maxLineas = 250;

  EstadoBt _estado = EstadoBt.desconectado;
  String? ultimoError;

  Stream<EstadoBt> get estados => _estadoCtrl.stream;
  Stream<LecturaSensores> get lecturas => _lecturaCtrl.stream;
  Stream<String> get logs => _logCtrl.stream;
  Stream<String> get terminal => _terminalCtrl.stream;
  List<String> get terminalLineas => List.unmodifiable(_terminal);
  EstadoBt get estado => _estado;
  bool get conectado => _estado == EstadoBt.conectado;
  LecturaSensores get lecturaActual => _parser.actual;

  void _setEstado(EstadoBt e) {
    _estado = e;
    _estadoCtrl.add(e);
  }

  void _log(String msg) => _logCtrl.add(msg);

  void _term(String linea) {
    final stamp = DateTime.now();
    final hh = stamp.hour.toString().padLeft(2, '0');
    final mm = stamp.minute.toString().padLeft(2, '0');
    final ss = stamp.second.toString().padLeft(2, '0');
    final entry = '[$hh:$mm:$ss] $linea';
    _terminal.add(entry);
    if (_terminal.length > _maxLineas) {
      _terminal.removeRange(0, _terminal.length - _maxLineas);
    }
    _terminalCtrl.add(entry);
  }

  void limpiarTerminal() {
    _terminal.clear();
    _term('— terminal limpia —');
  }

  static String _hex(List<int> bytes) => bytes
      .map((b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');

  static String _ascii(List<int> bytes) {
    final buf = StringBuffer();
    for (final b in bytes) {
      final v = b & 0xFF;
      if (v >= 0x20 && v <= 0x7E) {
        buf.writeCharCode(v);
      } else {
        buf.write('.');
      }
    }
    return buf.toString();
  }

  Future<bool> pedirPermisos() async {
    final pendientes = <Permission>[
      Permission.bluetooth,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.locationWhenInUse,
    ];
    final resultados = await pendientes.request();
    return resultados.values.every(
      (s) => s.isGranted || s.isLimited || s.isRestricted,
    );
  }

  Future<bool> asegurarBluetoothEncendido() async {
    final encendido = await _bt.isEnabled ?? false;
    if (!encendido) {
      await _bt.requestEnable();
    }
    return await _bt.isEnabled ?? false;
  }

  Future<List<BluetoothDevice>> dispositivosEmparejados() async {
    _setEstado(EstadoBt.buscando);
    try {
      final lista = await _bt.getBondedDevices();
      _setEstado(
        conectado ? EstadoBt.conectado : EstadoBt.desconectado,
      );
      return lista;
    } catch (e) {
      ultimoError = e.toString();
      _setEstado(EstadoBt.error);
      _term('ERR  listar dispositivos: $e');
      rethrow;
    }
  }

  Future<void> conectar(BluetoothDevice dispositivo) async {
    await desconectar();
    _parser.reset();
    _setEstado(EstadoBt.conectando);
    _log('Conectando a ${dispositivo.name}…');
    _term('…  Conectando a ${dispositivo.name ?? dispositivo.address}');
    try {
      _conexion = await BluetoothConnection.toAddress(dispositivo.address);
      _setEstado(EstadoBt.conectado);
      _log('Conectado a ${dispositivo.name ?? dispositivo.address}');
      _term('OK  Conectado (SPP). PIC: 9600 8N1 · B=0x42 ON · A=0x41 OFF');
      _subRx = _conexion!.input?.listen(
        (data) {
          _term('RX  "${_ascii(data)}"  [${_hex(data)}]');
          final lectura = _parser.alimentar(data);
          if (lectura != null) {
            _lecturaCtrl.add(lectura);
            if (lectura.temperatura != null) {
              _term('TEMP  ${lectura.temperatura} °C  [T]');
            }
            if (lectura.nivelCm != null) {
              final n = lectura.nivelCm!;
              final agua = n <= ProtocoloPic.umbralNivelCm;
              _term(
                'NIVEL  $n cm  (ultrasonico)  '
                '${agua ? "≤${ProtocoloPic.umbralNivelCm} → hay agua (L)" : ">${ProtocoloPic.umbralNivelCm} → sin agua (V)"}',
              );
            }
            if (lectura.humedadCodigo != null) {
              _term(
                'HUM   ${lectura.humedadTexto}  [${lectura.humedadCodigo}]  '
                '(P=baja M=media O=alta)',
              );
            }
          }
        },
        onDone: () {
          _log('Conexión cerrada por el dispositivo');
          _term('…  Conexión cerrada por el dispositivo');
          _setEstado(EstadoBt.desconectado);
        },
        onError: (Object e) {
          ultimoError = e.toString();
          _log('Error RX: $e');
          _term('ERR  RX: $e');
          _setEstado(EstadoBt.error);
        },
      );
    } catch (e) {
      ultimoError = e.toString();
      _log('No se pudo conectar: $e');
      _term('ERR  conectar: $e');
      _setEstado(EstadoBt.error);
      rethrow;
    }
  }

  /// Envía exactamente 1 byte por USART, como lee `RECIBIR_DATO` del PIC:
  ///   B = 0x42 → encender bomba · A = 0x41 → apagar bomba
  /// Sin CR/LF ni strings: el PIC hace CPFSEQ con ese único byte.
  Future<void> enviarComando(String cmd) async {
    if (_conexion == null || !(_conexion!.isConnected)) {
      _term('ERR  TX sin conexión');
      throw StateError('No hay conexión Bluetooth');
    }
    if (cmd.isEmpty) {
      throw ArgumentError('Comando vacío');
    }

    final byte = switch (cmd) {
      ProtocoloPic.cmdComenzar => ProtocoloPic.byteComenzar,
      ProtocoloPic.cmdDetener => ProtocoloPic.byteDetener,
      _ => cmd.codeUnitAt(0) & 0xFF,
    };
    final data = Uint8List.fromList([byte]);

    try {
      _conexion!.output.add(data);
      await _conexion!.output.allSent;
      final ch = (byte >= 0x20 && byte <= 0x7E)
          ? String.fromCharCode(byte)
          : '.';
      _term(
        'TX  "$ch"  [0x${byte.toRadixString(16).padLeft(2, '0').toUpperCase()}]  (1 byte, sin CR/LF)',
      );
      _log('TX → $ch');
    } catch (e) {
      ultimoError = e.toString();
      _term('ERR  TX: $e');
      rethrow;
    }
  }

  Future<void> llenarTanque() async {
    final lectura = _parser.actual;
    if (!lectura.puedeLlenar) {
      final motivo = lectura.motivoBloqueoLlenar;
      _term('BLOQUEO  Llenar (B) no enviado — $motivo');
      throw StateError(motivo.isEmpty ? 'Llenar bloqueado por nivel' : motivo);
    }
    await enviarComando(ProtocoloPic.cmdComenzar);
  }

  Future<void> vaciarTanque() => enviarComando(ProtocoloPic.cmdDetener);

  Future<void> desconectar() async {
    await _subRx?.cancel();
    _subRx = null;
    try {
      await _conexion?.close();
    } catch (_) {}
    _conexion = null;
    if (_estado != EstadoBt.error) {
      _setEstado(EstadoBt.desconectado);
    }
  }

  Future<void> dispose() async {
    await desconectar();
    await _estadoCtrl.close();
    await _lecturaCtrl.close();
    await _logCtrl.close();
    await _terminalCtrl.close();
  }
}
