import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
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

  EstadoBt _estado = EstadoBt.desconectado;
  String? ultimoError;

  Stream<EstadoBt> get estados => _estadoCtrl.stream;
  Stream<LecturaSensores> get lecturas => _lecturaCtrl.stream;
  Stream<String> get logs => _logCtrl.stream;
  EstadoBt get estado => _estado;
  bool get conectado => _estado == EstadoBt.conectado;
  LecturaSensores get lecturaActual => _parser.actual;

  void _setEstado(EstadoBt e) {
    _estado = e;
    _estadoCtrl.add(e);
  }

  void _log(String msg) => _logCtrl.add(msg);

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

  /// Dispositivos ya emparejados (el HC-05 debe emparejarse en Ajustes).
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
      rethrow;
    }
  }

  Future<void> conectar(BluetoothDevice dispositivo) async {
    await desconectar();
    _parser.reset();
    _setEstado(EstadoBt.conectando);
    _log('Conectando a ${dispositivo.name}…');
    try {
      _conexion = await BluetoothConnection.toAddress(dispositivo.address);
      _setEstado(EstadoBt.conectado);
      _log('Conectado a ${dispositivo.name ?? dispositivo.address}');
      _subRx = _conexion!.input?.listen(
        (data) {
          final lectura = _parser.alimentar(data);
          if (lectura != null) {
            _lecturaCtrl.add(lectura);
          }
        },
        onDone: () {
          _log('Conexión cerrada por el dispositivo');
          _setEstado(EstadoBt.desconectado);
        },
        onError: (Object e) {
          ultimoError = e.toString();
          _log('Error RX: $e');
          _setEstado(EstadoBt.error);
        },
      );
    } catch (e) {
      ultimoError = e.toString();
      _log('No se pudo conectar: $e');
      _setEstado(EstadoBt.error);
      rethrow;
    }
  }

  Future<void> enviarComando(String cmd) async {
    if (_conexion == null || !(_conexion!.isConnected)) {
      throw StateError('No hay conexión Bluetooth');
    }
    _conexion!.output.add(Uint8List.fromList(cmd.codeUnits));
    await _conexion!.output.allSent;
    _log('TX → $cmd');
  }

  Future<void> llenarTanque() => enviarComando(ProtocoloPic.cmdLlenar);
  Future<void> vaciarTanque() => enviarComando(ProtocoloPic.cmdVaciar);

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
  }
}
