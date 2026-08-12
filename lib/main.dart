import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';

import 'protocolo_pic.dart';
import 'servicio_bluetooth.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ControlRiegoApp());
}

class ControlRiegoApp extends StatelessWidget {
  const ControlRiegoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Control Riego PIC',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B6B4A),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const PantallaPrincipal(),
    );
  }
}

class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key});

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  final ServicioBluetooth _bt = ServicioBluetooth();
  final ScrollController _termScroll = ScrollController();

  EstadoBt _estado = EstadoBt.desconectado;
  LecturaSensores _lectura = const LecturaSensores();
  List<BluetoothDevice> _dispositivos = [];
  BluetoothDevice? _seleccionado;
  String _mensaje = 'Empareja el HC-05 en Ajustes del teléfono y luego conéctalo aquí.';
  bool _ocupado = false;
  final List<String> _terminal = [];

  @override
  void initState() {
    super.initState();
    _bt.estados.listen((e) {
      if (mounted) setState(() => _estado = e);
    });
    _bt.lecturas.listen((l) {
      if (!mounted) return;
      setState(() {
        if (l.nivelCm != null &&
            _lectura.nivelCm != null &&
            l.nivelCm != _lectura.nivelCm) {
          _nivelAnterior = _lectura.nivelCm;
        }
        _lectura = l;
      });
    });
    _bt.logs.listen((m) {
      if (mounted) setState(() => _mensaje = m);
    });
    _bt.terminal.listen((linea) {
      if (!mounted) return;
      setState(() => _terminal.add(linea));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_termScroll.hasClients) {
          _termScroll.jumpTo(_termScroll.position.maxScrollExtent);
        }
      });
    });
    _preparar();
  }

  Future<void> _preparar() async {
    setState(() => _ocupado = true);
    try {
      final ok = await _bt.pedirPermisos();
      if (!ok) {
        setState(() => _mensaje = 'Faltan permisos de Bluetooth / ubicación.');
        return;
      }
      await _bt.asegurarBluetoothEncendido();
      await _refrescarDispositivos();
    } catch (e) {
      setState(() => _mensaje = 'Error: $e');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _refrescarDispositivos() async {
    final lista = await _bt.dispositivosEmparejados();
    setState(() {
      _dispositivos = lista;
      if (_seleccionado != null) {
        final sigue = lista.any((d) => d.address == _seleccionado!.address);
        if (!sigue) _seleccionado = null;
      }
      if (_seleccionado == null && lista.isNotEmpty) {
        _seleccionado = lista.firstWhere(
          (d) => (d.name ?? '').toUpperCase().contains('HC-05'),
          orElse: () => lista.first,
        );
      }
      _mensaje = lista.isEmpty
          ? 'No hay dispositivos emparejados. Empareja el HC-05 (PIN 1234).'
          : 'Selecciona el HC-05 y pulsa Conectar.';
    });
  }

  Future<void> _conectar() async {
    if (_seleccionado == null) return;
    setState(() => _ocupado = true);
    try {
      await _bt.conectar(_seleccionado!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo conectar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _desconectar() async {
    setState(() => _ocupado = true);
    await _bt.desconectar();
    setState(() => _ocupado = false);
  }

  Future<void> _comando(Future<void> Function() accion, String etiqueta) async {
    try {
      await accion();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(etiqueta), duration: const Duration(seconds: 1)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _termScroll.dispose();
    _bt.dispose();
    super.dispose();
  }

  String get _textoEstado {
    switch (_estado) {
      case EstadoBt.desconectado:
        return 'Desconectado';
      case EstadoBt.buscando:
        return 'Buscando…';
      case EstadoBt.conectando:
        return 'Conectando…';
      case EstadoBt.conectado:
        return 'Conectado';
      case EstadoBt.error:
        return 'Error';
    }
  }

  String get _textoRiego {
    switch (_lectura.estadoRiego) {
      case ProtocoloPic.estadoPuedeRegar:
        return 'L · Hay agua para regar (ultrasonido ≤ ${ProtocoloPic.umbralNivelCm} cm)';
      case ProtocoloPic.estadoNoPuedeRegar:
        return 'V · No se puede regar (ultrasonido > ${ProtocoloPic.umbralNivelCm} cm)';
      default:
        return 'Esperando L/V del PIC (umbral ultrasonido ${ProtocoloPic.umbralNivelCm} cm)…';
    }
  }

  String get _textoTendenciaNivel {
    final n = _lectura.nivelCm;
    if (n == null) {
      return 'Sin trama N aún. Acércate al sensor: si llega N/L/V verás el cambio aquí y en la terminal.';
    }
    if (_nivelAnterior == null) {
      return 'Primera lectura de distancia.';
    }
    final delta = n - _nivelAnterior!;
    if (delta < 0) {
      return 'Acercando (↓ ${-delta} cm): menos distancia ⇒ más agua cerca del sensor.';
    }
    if (delta > 0) {
      return 'Alejando (↑ $delta cm): más distancia ⇒ menos agua / tanque más vacío.';
    }
    return 'Distancia estable.';
  }

  String _fmt(int? v) => v?.toString() ?? '—';

  int? _nivelAnterior;

  @override
  Widget build(BuildContext context) {
    final conectado = _estado == EstadoBt.conectado;
    final puedeLlenar = conectado && _lectura.puedeLlenar;
    final colorEstado = switch (_estado) {
      EstadoBt.conectado => const Color(0xFF1B6B4A),
      EstadoBt.error => const Color(0xFFB3261E),
      EstadoBt.conectando || EstadoBt.buscando => const Color(0xFFC47B1A),
      _ => const Color(0xFF5F6368),
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F4),
      appBar: AppBar(
        title: const Text('Control riego · PIC18F4550'),
        backgroundColor: const Color(0xFF1B6B4A),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Actualizar lista',
            onPressed: _ocupado ? null : _refrescarDispositivos,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Tarjeta(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bluetooth, color: colorEstado),
                      const SizedBox(width: 8),
                      Text(
                        _textoEstado,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: colorEstado,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<BluetoothDevice>(
                    // ignore: deprecated_member_use
                    value: _seleccionado,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Dispositivo HC-05',
                      border: OutlineInputBorder(),
                    ),
                    items: _dispositivos
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(
                              '${d.name ?? "Sin nombre"} (${d.address})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: conectado || _ocupado
                        ? null
                        : (d) => setState(() => _seleccionado = d),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: (_ocupado || conectado || _seleccionado == null)
                              ? null
                              : _conectar,
                          icon: const Icon(Icons.link),
                          label: const Text('Conectar'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (_ocupado || !conectado) ? null : _desconectar,
                          icon: const Icon(Icons.link_off),
                          label: const Text('Desconectar'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _mensaje,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF3C4043)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Sensores',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            _Tarjeta(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.sensors, color: Color(0xFF1B6B4A)),
                      const SizedBox(width: 8),
                      Text(
                        'Ultrasonido (NIVEL_TANQUE)',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _fmt(_lectura.nivelCm),
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1B6B4A),
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(
                          'cm',
                          style: TextStyle(fontSize: 16, color: Color(0xFF5F6368)),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _lectura.nivelCm == null
                            ? '—'
                            : (_lectura.hayAguaPorNivel == true
                                ? 'Hay agua'
                                : 'Sin agua'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _lectura.hayAguaPorNivel == true
                              ? const Color(0xFF1B6B4A)
                              : const Color(0xFFB3261E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 10,
                      // Distancia menor = más lleno: mapear 0..30 cm → 1..0
                      value: _lectura.nivelCm == null
                          ? 0
                          : (1.0 -
                                  (_lectura.nivelCm!.clamp(0, 30) / 30.0))
                              .clamp(0.05, 1.0),
                      backgroundColor: const Color(0xFFE8EEF0),
                      color: const Color(0xFF0284C7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _textoTendenciaNivel,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF3C4043)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Umbral PIC (Proyecto-3): ≤${ProtocoloPic.umbralNivelCm} cm = L, '
                    '>${ProtocoloPic.umbralNivelCm} cm = V. '
                    'Acércate al sensor para ver bajar los cm.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF5F6368)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _SensorTile(
              titulo: 'Nivel (N) · trama BT',
              valor: _fmt(_lectura.nivelCm),
              unidad: 'cm',
              icono: Icons.straighten,
              color: const Color(0xFF1B6B4A),
              anchoCompleto: true,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _SensorTile(
                    titulo: 'Temperatura (T)',
                    valor: _fmt(_lectura.temperatura),
                    unidad: '°C',
                    icono: Icons.thermostat,
                    color: const Color(0xFFD97706),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SensorTile(
                    titulo: 'Humedad (H)',
                    valor: _lectura.humedadCodigo != null
                        ? _lectura.humedadTexto
                        : _fmt(_lectura.humedad),
                    unidad: _lectura.humedadCodigo != null
                        ? '(${_lectura.humedadCodigo})'
                        : '',
                    icono: Icons.water_drop,
                    color: switch (_lectura.humedadCodigo) {
                      ProtocoloPic.humBaja => const Color(0xFFB3261E),
                      ProtocoloPic.humMedia => const Color(0xFFC47B1A),
                      ProtocoloPic.humAlta => const Color(0xFF0284C7),
                      _ => const Color(0xFF0284C7),
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _Tarjeta(
              child: Row(
                children: [
                  Icon(
                    _lectura.estadoRiego == ProtocoloPic.estadoNoPuedeRegar
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_outline,
                    color: _lectura.estadoRiego == ProtocoloPic.estadoNoPuedeRegar
                        ? const Color(0xFFB3261E)
                        : const Color(0xFF1B6B4A),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_textoRiego)),
                ],
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Proyecto-4: T=temperatura °C, H+P/M/O=humedad, N=cm. '
              'Llenar (B) solo si nivel ≤ 20 cm. Detener (A) siempre.',
              style: TextStyle(fontSize: 11, color: Color(0xFF5F6368)),
            ),
            const SizedBox(height: 20),
            Text(
              'Control del tanque',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: puedeLlenar
                            ? const Color(0xFF0284C7)
                            : const Color(0xFF9AA0A6),
                      ),
                      onPressed: !puedeLlenar
                          ? null
                          : () => _comando(_bt.llenarTanque, 'Comenzar / Llenar (B)'),
                      icon: const Icon(Icons.arrow_upward),
                      label: const Text('Llenar'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFB3261E),
                      ),
                      onPressed: !conectado
                          ? null
                          : () => _comando(_bt.vaciarTanque, 'Detener (A)'),
                      icon: const Icon(Icons.stop),
                      label: const Text('Detener'),
                    ),
                  ),
                ),
              ],
            ),
            if (conectado && !_lectura.puedeLlenar) ...[
              const SizedBox(height: 8),
              Text(
                _lectura.motivoBloqueoLlenar,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB3261E),
                ),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'Llenar (B) solo si nivel ≤ ${ProtocoloPic.umbralNivelCm} cm. '
              'Detener (A) siempre disponible. Bloqueo solo en la app Flutter.',
              style: TextStyle(fontSize: 12, color: Color(0xFF5F6368)),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'Terminal BT',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    setState(() => _terminal.clear());
                    _bt.limpiarTerminal();
                  },
                  child: const Text('Limpiar'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 220,
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1D1E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF333738)),
              ),
              child: _terminal.isEmpty
                  ? const Text(
                      'Aquí verás TX (app→PIC), RX (PIC→app) y errores.\n'
                      'Conecta el HC-05 y pulsa Llenar/Detener.',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Color(0xFF9AA0A6),
                      ),
                    )
                  : ListView.builder(
                      controller: _termScroll,
                      itemCount: _terminal.length,
                      itemBuilder: (context, i) {
                        final line = _terminal[i];
                        Color color = const Color(0xFFE8EAED);
                        if (line.contains('TX  ')) {
                          color = const Color(0xFF7CB342);
                        } else if (line.contains('RX  ')) {
                          color = const Color(0xFF64B5F6);
                        } else if (line.contains('ERR ')) {
                          color = const Color(0xFFEF5350);
                        } else if (line.contains('OK  ')) {
                          color = const Color(0xFFFFD54F);
                        }
                        return Text(
                          line,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            height: 1.35,
                            color: color,
                          ),
                        );
                      },
                    ),
            ),
            if (_ocupado) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDDE5E0)),
      ),
      child: child,
    );
  }
}

class _SensorTile extends StatelessWidget {
  const _SensorTile({
    required this.titulo,
    required this.valor,
    required this.unidad,
    required this.icono,
    required this.color,
    this.anchoCompleto = false,
  });

  final String titulo;
  final String valor;
  final String unidad;
  final IconData icono;
  final Color color;
  final bool anchoCompleto;

  @override
  Widget build(BuildContext context) {
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, color: color, size: 20),
              const SizedBox(width: 6),
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF3C4043),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                valor,
                style: TextStyle(
                  fontSize: anchoCompleto ? 40 : 32,
                  fontWeight: FontWeight.w800,
                  color: color,
                  height: 1,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  unidad,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF5F6368),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
