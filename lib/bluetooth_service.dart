import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';

import 'protocolo_bt.dart';

typedef LecturasCallback = void Function(LecturasSensores lecturas);
typedef EstadoCallback = void Function(String mensaje);

class BluetoothHc05Service {
  BluetoothConnection? _connection;
  StreamSubscription<Uint8List>? _sub;
  final ProtocoloBtParser _parser = ProtocoloBtParser();

  LecturasCallback? onLecturas;
  EstadoCallback? onEstado;

  bool get conectado => _connection?.isConnected ?? false;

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

  Future<bool> bluetoothEncendido() async {
    return await FlutterBluetoothSerial.instance.isEnabled ?? false;
  }

  Future<void> solicitarEncenderBluetooth() async {
    await FlutterBluetoothSerial.instance.requestEnable();
  }

  Future<List<BluetoothDevice>> dispositivosEmparejados() async {
    final bonded = await FlutterBluetoothSerial.instance.getBondedDevices();
    return bonded.toList()
      ..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
  }

  Future<void> conectar(BluetoothDevice device) async {
    await desconectar();
    onEstado?.call('Conectando a ${device.name ?? device.address}…');

    final connection = await BluetoothConnection.toAddress(device.address);
    _connection = connection;
    onEstado?.call('Conectado a ${device.name ?? 'HC-05'}');

    _sub = connection.input?.listen(
      (data) {
        _parser.alimentarBytes(data);
        onLecturas?.call(_parser.lecturas);
      },
      onDone: () {
        onEstado?.call('Desconectado');
        _connection = null;
      },
      onError: (Object e) {
        onEstado?.call('Error de recepción: $e');
      },
    );
  }

  Future<void> enviarComando(String comando) async {
    final conn = _connection;
    if (conn == null || !conn.isConnected) {
      throw StateError('No hay conexión Bluetooth');
    }
    conn.output.add(Uint8List.fromList(comando.codeUnits));
    await conn.output.allSent;
  }

  Future<void> llenar() => enviarComando(ComandosBt.llenar);

  Future<void> vaciar() => enviarComando(ComandosBt.vaciar);

  Future<void> desconectar() async {
    await _sub?.cancel();
    _sub = null;
    await _connection?.close();
    _connection = null;
  }

  void dispose() {
    unawaited(desconectar());
  }
}
