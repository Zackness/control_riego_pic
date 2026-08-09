/// Protocolo serial HC-05 ↔ PIC18F4550 (9600 8N1)
///
/// PIC → App (ciclo continuo):
///   Tddd Hddd Nddd
/// donde cada `ddd` son 3 dígitos ASCII (centena, decena, unidad).
///
/// Estados ocasionales del PIC:
///   L = tanque con nivel suficiente (riego permitido)
///   V = tanque vacío (no se puede regar)
///
/// App → PIC:
///   B = encender bomba (llenar / regar)
///   A = apagar bomba (detener / vaciar control)
class ComandosBt {
  static const llenar = 'B';
  static const vaciar = 'A';
}

class LecturasSensores {
  const LecturasSensores({
    this.temperatura,
    this.humedad,
    this.nivelCm,
    this.estadoTanque,
  });

  final int? temperatura;
  final int? humedad;
  final int? nivelCm;

  /// `lleno`, `vacio` o null si aún no hay aviso.
  final String? estadoTanque;

  LecturasSensores copyWith({
    int? temperatura,
    int? humedad,
    int? nivelCm,
    String? estadoTanque,
  }) {
    return LecturasSensores(
      temperatura: temperatura ?? this.temperatura,
      humedad: humedad ?? this.humedad,
      nivelCm: nivelCm ?? this.nivelCm,
      estadoTanque: estadoTanque ?? this.estadoTanque,
    );
  }
}

/// Parser incremental del flujo de bytes del PIC.
class ProtocoloBtParser {
  final StringBuffer _digitos = StringBuffer();
  String? _campo;

  LecturasSensores lecturas = const LecturasSensores();

  /// Consume un byte (0–255) y actualiza [lecturas] cuando completa un valor.
  void alimentar(int byte) {
    final char = String.fromCharCode(byte);

    if (char == 'T' || char == 'H' || char == 'N') {
      _cerrarCampoSiPendiente();
      _campo = char;
      _digitos.clear();
      return;
    }

    if (char == 'L') {
      lecturas = lecturas.copyWith(estadoTanque: 'lleno');
      return;
    }

    if (char == 'V') {
      lecturas = lecturas.copyWith(estadoTanque: 'vacio');
      return;
    }

    if (_campo != null && byte >= 0x30 && byte <= 0x39) {
      _digitos.write(char);
      if (_digitos.length >= 3) {
        _cerrarCampoSiPendiente();
      }
    }
  }

  void alimentarBytes(List<int> bytes) {
    for (final b in bytes) {
      alimentar(b);
    }
  }

  void _cerrarCampoSiPendiente() {
    if (_campo == null || _digitos.isEmpty) {
      _campo = null;
      _digitos.clear();
      return;
    }

    final valor = int.tryParse(_digitos.toString());
    if (valor != null) {
      switch (_campo) {
        case 'T':
          lecturas = lecturas.copyWith(temperatura: valor);
        case 'H':
          lecturas = lecturas.copyWith(humedad: valor);
        case 'N':
          lecturas = lecturas.copyWith(nivelCm: valor);
      }
    }

    _campo = null;
    _digitos.clear();
  }
}
