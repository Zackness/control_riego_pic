/// Protocolo serie con el PIC18F4550 vía HC-05 (9600 8N1).
///
/// PIC → App (cíclico):
///   Txxx  temperatura (3 dígitos ASCII)
///   Hyyy  humedad     (3 dígitos ASCII)
///   Nzzz  nivel cm    (3 dígitos ASCII)
///   L     tanque listo para regar
///   V     tanque vacío (no se puede regar)
///
/// App → PIC:
///   B  encender bomba (llenar / regar)
///   A  apagar bomba   (detener / vaciar control)
class ProtocoloPic {
  static const int llenar = 0x42; // 'B'
  static const int vaciar = 0x41; // 'A'

  static const String cmdLlenar = 'B';
  static const String cmdVaciar = 'A';
}

class LecturaSensores {
  final int temperatura;
  final int humedad;
  final int nivelCm;
  final String? estadoTanque; // 'L', 'V' o null

  const LecturaSensores({
    this.temperatura = 0,
    this.humedad = 0,
    this.nivelCm = 0,
    this.estadoTanque,
  });

  LecturaSensores copyWith({
    int? temperatura,
    int? humedad,
    int? nivelCm,
    String? estadoTanque,
  }) {
    return LecturaSensores(
      temperatura: temperatura ?? this.temperatura,
      humedad: humedad ?? this.humedad,
      nivelCm: nivelCm ?? this.nivelCm,
      estadoTanque: estadoTanque ?? this.estadoTanque,
    );
  }
}

/// Parsea el flujo de bytes que envía el PIC.
class ParserBluetoothPic {
  final StringBuffer _buf = StringBuffer();
  LecturaSensores _actual = const LecturaSensores();

  LecturaSensores get actual => _actual;

  /// Devuelve la lectura actualizada si hubo un cambio parseable.
  LecturaSensores? alimentar(List<int> bytes) {
    for (final b in bytes) {
      final c = String.fromCharCode(b);
      if (c == 'L' || c == 'V') {
        _actual = _actual.copyWith(estadoTanque: c);
        continue;
      }
      if (c == 'T' || c == 'H' || c == 'N') {
        _buf.clear();
        _buf.write(c);
        continue;
      }
      if (_buf.isEmpty) continue;
      if (RegExp(r'[0-9]').hasMatch(c)) {
        _buf.write(c);
        if (_buf.length == 4) {
          _aplicarTrama(_buf.toString());
          _buf.clear();
        }
      } else {
        _buf.clear();
      }
    }
    return _actual;
  }

  void _aplicarTrama(String trama) {
    final tipo = trama[0];
    final valor = int.tryParse(trama.substring(1)) ?? 0;
    switch (tipo) {
      case 'T':
        _actual = _actual.copyWith(temperatura: valor);
      case 'H':
        _actual = _actual.copyWith(humedad: valor);
      case 'N':
        _actual = _actual.copyWith(nivelCm: valor);
    }
  }

  void reset() {
    _buf.clear();
    _actual = const LecturaSensores();
  }
}
