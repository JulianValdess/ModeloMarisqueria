import 'dart:async';

import 'package:flutter/material.dart';

import '../api/cliente_api.dart';
import '../formato.dart';
import '../modelos/supervision.dart';
import 'comunes.dart';

/// Supervision: quien todavia no pasa el chequeo hoy, como va cada area hoy y los indicadores del
/// panel en version compacta. Se actualiza jalando la lista hacia abajo.
class SupervisionPantalla extends StatefulWidget {
  const SupervisionPantalla({super.key, required this.api});

  final ClienteApi api;

  @override
  State<SupervisionPantalla> createState() => _SupervisionPantallaState();
}

class _Datos {
  _Datos(this.turno, this.hoy, this.periodo);

  final TurnoActual turno;
  final Tableros hoy;
  final Tableros periodo; // ultimos 30 dias
}

class _SupervisionPantallaState extends State<SupervisionPantalla> {
  _Datos? _datos;
  Object? _error;
  bool _cargando = true;

  /// Area elegida en los filtros; null = todas.
  String? _area;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _datos == null;
      _error = null;
    });
    final hoy = DateTime.now();
    try {
      final (turno, delDia, periodo) = await (
        widget.api.obtenerTurnoActual(),
        widget.api.obtenerTableros(desde: hoy, hasta: hoy),
        widget.api.obtenerTableros(),
      ).wait;
      if (mounted) setState(() => _datos = _Datos(turno, delDia, periodo));
    } on ParallelWaitError<(TurnoActual?, Tableros?, Tableros?), (AsyncError?, AsyncError?, AsyncError?)> catch (e) {
      if (mounted) setState(() => _error = e.errors.$1?.error ?? e.errors.$2?.error ?? e.errors.$3?.error);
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
          Card(
            color: tema.colorScheme.errorContainer,
            child: ListTile(
              leading: const Icon(Icons.wifi_off),
              title: const Text('No se pudo actualizar'),
              subtitle: Text(_error is ErrorApi ? (_error as ErrorApi).mensaje : '$_error'),
            ),
          ),

        // ---------- Filtro de area ----------
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final area in [null, ...areas])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(area ?? 'Todas las áreas'),
                    selected: _area == area,
                    onSelected: (_) => setState(() => _area = area),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ---------- Cifras del dia ----------
        Row(
          children: [
            Expanded(child: _Cifra(valor: '$pasaron de $total', texto: 'ya pasaron hoy')),
            const SizedBox(width: 12),
            Expanded(
              child: _Cifra(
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

        // ---------- Ultimos 30 dias (los indicadores del panel, compactos) ----------
        TituloSeccion('Últimos 30 días'),
        _Resumen30Dias(t: d.periodo),
      ],
    );
  }
}

/// Una cifra grande con su explicacion.
class _Cifra extends StatelessWidget {
  const _Cifra({required this.valor, required this.texto, this.resaltar = false});

  final String valor;
  final String texto;
  final bool resaltar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      color: resaltar ? tema.colorScheme.tertiaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(valor, style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            Text(texto),
          ],
        ),
      ),
    );
  }
}

/// Version compacta de los Tableros del panel.
class _Resumen30Dias extends StatelessWidget {
  const _Resumen30Dias({required this.t});

  final Tableros t;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (t.totalVerificaciones == 0) return const Text('No hay verificaciones en los últimos 30 días.');

    final horas = t.porHora.where((h) => h.porcentaje != null).toList();
    final horaMasBaja = horas.isEmpty ? null : horas.reduce((a, b) => a.porcentaje! <= b.porcentaje! ? a : b);
    // Se resalta solo si UNA prenda domina (igual que en el panel): con empate no hay una sola causa.
    final masFalta = t.faltas.length > 1 && t.faltas[0].veces > t.faltas[1].veces ? t.faltas.first : null;
    final aAtender = t.empleados.where((e) => e.porcentaje != null).take(3).toList(); // vienen del menor al mayor

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Cumplimiento: ${porcentaje(t.porcentajeTotal)}', style: tema.textTheme.titleLarge),
            Text('${t.totalVerificaciones} verificaciones · ${t.totalIncumplimientos} no cumplieron'),
            const Divider(height: 24),
            Text('Qué prenda falta más', style: tema.textTheme.titleSmall),
            for (final f in t.faltas)
              BarraPorcentaje(
                etiqueta: f.clase,
                valor: f.porcentajeDeIncumplimientos,
                detalle: 'faltó ${f.veces} ${f.veces == 1 ? 'vez' : 'veces'}',
                color: masFalta?.clase == f.clase ? tema.colorScheme.tertiary : null,
              ),
            const Divider(height: 24),
            Text('Por área', style: tema.textTheme.titleSmall),
            for (final a in t.porArea) BarraPorcentaje(etiqueta: a.etiqueta, valor: a.porcentaje),
            if (horaMasBaja != null) ...[
              const Divider(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text('Hora más baja: ${horaMasBaja.etiqueta}:00 (${porcentaje(horaMasBaja.porcentaje)})'),
                subtitle: const Text('Para ver si baja al final del turno.'),
              ),
            ],
            if (aAtender.isNotEmpty) ...[
              const Divider(height: 24),
              Text('Con menor cumplimiento', style: tema.textTheme.titleSmall),
              for (final e in aAtender)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.nombre),
                  subtitle: Text('${e.area} · ${e.diasConIncidencia} días con incidencia'),
                  trailing: Text(porcentaje(e.porcentaje), style: tema.textTheme.titleMedium),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
