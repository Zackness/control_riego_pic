/// Protocolo serie según `Proyecto-3.ASM` (HC-05, 9600 8N1).
///
/// App → PIC (`RECIBIR_DATO`):
///   'B' (0x42) bomba ON · 'A' (0x41) bomba OFF
///
/// PIC → App (`ENVIAR_DATOS_BT` / Proyecto-4):
///   Tddd          temperatura en °C (TEMP_CAD = ADC/5, 3 dígitos ASCII)
///   H + letra     humedad por rangos YL-69:
///                   P = BAJA  (ADC 200–255, ESTADO_HUM=0)
///                   M = MEDIA (ADC 111–199, ESTADO_HUM=1)
///                   O = ALTA  (ADC 0–110,   ESTADO_HUM=2)
///   Nddd          nivel ultrasonido cm
///   #             fin de trama
///   L / V         riego (L si humedad baja y tanque ≤ umbral)
///
/// Umbral tanque en EVALUAR_RIEGO: NIVEL_TANQUE > 20 → V
class ProtocoloPic {
  static const String prefijoTemperatura = 'T';
  static const String prefijoHumedad = 'H';
  static const String prefijoNivel = 'N';
  static const String estadoPuedeRegar = 'L';
  static const String estadoNoPuedeRegar = 'V';
  static const String finTrama = '#';

  /// Proyecto-3: CPFSGT NIVEL_TANQUE con .20
  static const int umbralNivelCm = 20;

  /// Letras tras 'H' (NIVELES_HUM / ENVIAR_DATOS_BT)
  static const String humBaja = 'P';
  static const String humMedia = 'M';
  static const String humAlta = 'O';

  static const int byteComenzar = 0x42;
  static const int byteDetener = 0x41;
  static const String cmdComenzar = 'B';
  static const String cmdDetener = 'A';
  static const String cmdLlenar = cmdComenzar;
  static const String cmdVaciar = cmdDetener;

  static String textoHumedad(String? codigo) {
    switch (codigo) {
      case humBaja:
        return 'Baja';
      case humMedia:
        return 'Media';
      case humAlta:
        return 'Alta';
      default:
        return '—';
    }
  }
}

class LecturaSensores {
  final int? temperatura;

  /// Código P/M/O (Proyecto-3). Null si aún no llega.
  final String? humedadCodigo;

  /// Compat: valor numérico si el firmware viejo mandaba Hddd.
  final int? humedad;

  final int? nivelCm;
  final String? estadoRiego;

  const LecturaSensores({
    this.temperatura,
    this.humedadCodigo,
    this.humedad,
    this.nivelCm,
    this.estadoRiego,
  });

  String get humedadTexto => ProtocoloPic.textoHumedad(humedadCodigo);

  bool? get hayAguaPorNivel {
    final n = nivelCm;
    if (n == null) return null;
    return n <= ProtocoloPic.umbralNivelCm;
  }

  /// Prioridad a cm; ≤ 20 cm permite Llenar.
  bool get puedeLlenar {
    if (nivelCm != null) {
      return nivelCm! <= ProtocoloPic.umbralNivelCm;
    }
    if (estadoRiego == ProtocoloPic.estadoNoPuedeRegar) return false;
    if (estadoRiego == ProtocoloPic.estadoPuedeRegar) return true;
    return true;
  }

  String get motivoBloqueoLlenar {
    if (nivelCm != null && nivelCm! > ProtocoloPic.umbralNivelCm) {
      return 'Bloqueado: $nivelCm cm > ${ProtocoloPic.umbralNivelCm} cm '
          '(poca agua / sensor lejos).';
    }
    if (nivelCm == null && estadoRiego == ProtocoloPic.estadoNoPuedeRegar) {
      return 'Bloqueado: estado V (sin agua). Esperando nivel N…';
    }
    return '';
  }

  LecturaSensores copyWith({
    int? temperatura,
    String? humedadCodigo,
    int? humedad,
    int? nivelCm,
    String? estadoRiego,
  }) {
    return LecturaSensores(
      temperatura: temperatura ?? this.temperatura,
      humedadCodigo: humedadCodigo ?? this.humedadCodigo,
      humedad: humedad ?? this.humedad,
      nivelCm: nivelCm ?? this.nivelCm,
      estadoRiego: estadoRiego ?? this.estadoRiego,
    );
  }
}

class ParserBluetoothPic {
  String? _campo;
  final StringBuffer _digitos = StringBuffer();
  LecturaSensores _actual = const LecturaSensores();
  bool _cambio = false;

  LecturaSensores get actual => _actual;

  void _aplicarNivel(int valor) {
    final estado = valor <= ProtocoloPic.umbralNivelCm
        ? ProtocoloPic.estadoPuedeRegar
        : ProtocoloPic.estadoNoPuedeRegar;
    if (_actual.nivelCm != valor || _actual.estadoRiego != estado) {
      _actual = _actual.copyWith(nivelCm: valor, estadoRiego: estado);
      _cambio = true;
    }
  }

  void _aplicarHumedadCodigo(String codigo) {
    if (_actual.humedadCodigo != codigo) {
      _actual = _actual.copyWith(humedadCodigo: codigo);
      _cambio = true;
    }
  }

  LecturaSensores? alimentar(List<int> bytes) {
    _cambio = false;
    for (final b in bytes) {
      final c = String.fromCharCode(b);

      if (c == ProtocoloPic.finTrama) {
        _cerrarCampo();
        continue;
      }

      if (c == ProtocoloPic.estadoPuedeRegar ||
          c == ProtocoloPic.estadoNoPuedeRegar) {
        _cerrarCampo();
        if (_actual.nivelCm != null) {
          final segunCm = _actual.nivelCm! <= ProtocoloPic.umbralNivelCm
              ? ProtocoloPic.estadoPuedeRegar
              : ProtocoloPic.estadoNoPuedeRegar;
          if (_actual.estadoRiego != segunCm) {
            _actual = _actual.copyWith(estadoRiego: segunCm);
            _cambio = true;
          }
        } else if (_actual.estadoRiego != c) {
          _actual = _actual.copyWith(estadoRiego: c);
          _cambio = true;
        }
        continue;
      }

      if (c == ProtocoloPic.prefijoTemperatura ||
          c == ProtocoloPic.prefijoHumedad ||
          c == ProtocoloPic.prefijoNivel) {
        _cerrarCampo();
        _campo = c;
        _digitos.clear();
        continue;
      }

      // Proyecto-3: tras H viene P / M / O
      if (_campo == ProtocoloPic.prefijoHumedad &&
          (c == ProtocoloPic.humBaja ||
              c == ProtocoloPic.humMedia ||
              c == ProtocoloPic.humAlta)) {
        _aplicarHumedadCodigo(c);
        _campo = null;
        _digitos.clear();
        continue;
      }

      if (_campo == null) continue;

      if (b >= 0x30 && b <= 0x39) {
        _digitos.write(c);
        if (_digitos.length >= 3) {
          _cerrarCampo();
        }
      } else if (_campo == ProtocoloPic.prefijoNivel &&
          _digitos.isEmpty &&
          b <= 200 &&
          !_esPrefijoOEstado(c) &&
          !_esLetraAscii(b)) {
        _aplicarNivel(b);
        _campo = null;
      } else {
        _cerrarCampo();
        _campo = null;
        _digitos.clear();
      }
    }
    return _cambio ? _actual : null;
  }

  bool _esLetraAscii(int b) =>
      (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A);

  bool _esPrefijoOEstado(String c) {
    return c == ProtocoloPic.prefijoTemperatura ||
        c == ProtocoloPic.prefijoHumedad ||
        c == ProtocoloPic.prefijoNivel ||
        c == ProtocoloPic.estadoPuedeRegar ||
        c == ProtocoloPic.estadoNoPuedeRegar ||
        c == ProtocoloPic.finTrama;
  }

  void _cerrarCampo() {
    if (_campo == null) return;
    if (_digitos.isNotEmpty) {
      final valor = int.tryParse(_digitos.toString());
      if (valor != null) {
        switch (_campo) {
          case ProtocoloPic.prefijoTemperatura:
            if (_actual.temperatura != valor) {
              _actual = _actual.copyWith(temperatura: valor);
              _cambio = true;
            }
          case ProtocoloPic.prefijoHumedad:
            // Compat firmware viejo Hddd
            if (_actual.humedad != valor) {
              _actual = _actual.copyWith(humedad: valor);
              _cambio = true;
            }
          case ProtocoloPic.prefijoNivel:
            _aplicarNivel(valor);
        }
      }
    }
    _campo = null;
    _digitos.clear();
  }

  void reset() {
    _campo = null;
    _digitos.clear();
    _actual = const LecturaSensores();
    _cambio = false;
  }
}
