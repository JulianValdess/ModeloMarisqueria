import 'dart:async';

import 'package:flutter/material.dart';

import '../api/cliente_api.dart';
import '../formato.dart';
import '../modelos/supervision.dart';
import 'comunes.dart';

/// Supervision: quien todavia no pasa el chequeo hoy y como va cada area. Lo de otros periodos esta en
/// Estadisticas. Se actualiza al entrar y jalando la lista hacia abajo.
class SupervisionPantalla extends StatefulWidget {
  const SupervisionPantalla({super.key, required this.api, required this.activa});

  final ClienteApi api;
  final bool activa;

  @override
  State<SupervisionPantalla> createState() => _SupervisionPantallaState();
}

class _Datos {
  _Datos(this.turno, this.hoy);

  final TurnoActual turno;
  final Tableros hoy;
}

class _SupervisionPantallaState extends State<SupervisionPantalla> with RecargaAlEntrar {
  _Datos? _datos;
  Object? _error;
  bool _cargando = true;

  /// Area elegida en los filtros; null = todas.
  String? _area;

  @override
  bool esActiva(SupervisionPantalla pantalla) => pantalla.activa;

  @override
  Future<void> recargar() => _cargar();

  Future<void> _cargar() async {
    setState(() {
      _cargando = _datos == null;
      _error = null;
    });
    final hoy = DateTime.now();
    try {
      final (turno, delDia) = await (
        widget.api.obtenerTurnoActual(),
        widget.api.obtenerTableros(desde: hoy, hasta: hoy),
      ).wait;
      if (mounted) setState(() => _datos = _Datos(turno, delDia));
    } on ParallelWaitError<(TurnoActual?, Tableros?), (AsyncError?, AsyncError?)> catch (e) {
      if (mounted) setState(() => _error = e.errors.$1?.error ?? e.errors.$2?.error);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    final datos = _datos;
    return RefreshIndicator(
      onRefresh: _cargar,
      child: datos == null
          ? VistaError(error: _error!, alReintentar: _cargar)
          : _contenido(context, datos),
    );
  }

  Widget _contenido(BuildContext context, _Datos d) {
    final tema = Theme.of(context);
    final areas = {
      for (final c in [...d.turno.pasaron, ...d.turno.noHanCumplido, ...d.turno.sinVerificar]) c.area,
    }.toList()
      ..sort();
    bool delArea(Chequeo c) => _area == null || c.area == _area;
    final noHanCumplido = d.turno.noHanCumplido.where(delArea).toList();
    final sinVerificar = d.turno.sinVerificar.where(delArea).toList();
    final pasaron = d.turno.pasaron.where(delArea).length;
    final pendientes = noHanCumplido.length + sinVerificar.length;
    final total = pasaron + pendientes;

    return ListView(
      key: const Key('lista-supervision'),
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null)
          AvisoSinActualizar(error: _error!),

        // ---------- Filtro de area ----------
        FiltroOpciones<String?>(
          opciones: [(null, 'Todas las áreas'), for (final a in areas) (a, a)],
          elegida: _area,
          alElegir: (area) => setState(() => _area = area),
        ),
        const SizedBox(height: 12),

        // ---------- Cifras del dia ----------
        Row(
          children: [
            Expanded(child: Cifra(valor: '$pasaron de $total', texto: 'ya pasaron hoy')),
            const SizedBox(width: 12),
            Expanded(
              child: Cifra(
                valor: '$pendientes',
                texto: pendientes == 1 ? 'pendiente' : 'pendientes',
                resaltar: pendientes > 0,
              ),
            ),
          ],
        ),

        // ---------- Quienes todavia no pasan ----------
        TituloSeccion('Todavía no pasan el chequeo', contador: pendientes),
        if (pendientes == 0)
          const Card(
            child: ListTile(
              leading: Icon(Icons.celebration),
              title: Text('Todos ya pasaron el chequeo de hoy.'),
            ),
          ),
        // Primero quienes se verificaron y no cumplieron: son los que hay que buscar.
        for (final c in noHanCumplido)
          Card(
            color: tema.colorScheme.tertiaryContainer,
            child: ListTile(
              leading: const Icon(Icons.priority_high),
              title: Text(c.nombre),
              subtitle: Text('${c.numeroEmpleado} · ${c.area}\n'
                  'Le faltó ${unirConY(c.faltaronEnLaUltima)}'
                  '${c.ultimaVerificacion == null ? '' : ' a las ${hora(c.ultimaVerificacion!)}'}'),
              isThreeLine: true,
            ),
          ),
        for (final c in sinVerificar)
          Card(
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: Text(c.nombre),
              subtitle: Text('${c.numeroEmpleado} · ${c.area}\nNo se ha verificado'),
              isThreeLine: true,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(d.turno.nota, style: tema.textTheme.bodySmall),
        ),

        // ---------- Hoy por area ----------
        TituloSeccion('Hoy por área'),
        if (d.hoy.porArea.isEmpty)
          const Text('Todavía no hay verificaciones hoy.')
        else
          for (final a in d.hoy.porArea)
            BarraPorcentaje(etiqueta: a.etiqueta, valor: a.porcentaje, detalle: '${a.cumplen} de ${a.verificaciones} cumplieron'),
      ],
    );
  }
}
