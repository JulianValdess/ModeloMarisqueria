import 'package:flutter/material.dart';

import '../api/cliente_api.dart';
import '../formato.dart';
import '../modelos/supervision.dart';
import 'comunes.dart';
import 'grafica_porcentaje.dart';

/// Estadisticas (solo supervisor): los Tableros del panel en el telefono. Salen de la misma API, asi que
/// dan los mismos numeros.
class EstadisticasPantalla extends StatefulWidget {
  const EstadisticasPantalla({super.key, required this.api, required this.activa});

  final ClienteApi api;
  final bool activa;

  @override
  State<EstadisticasPantalla> createState() => _EstadisticasPantallaState();
}

class _EstadisticasPantallaState extends State<EstadisticasPantalla> with RecargaAlEntrar {
  Tableros? _datos;
  List<Area> _areas = [];
  Object? _error;

  int _dias = 30;
  int? _areaId;

  /// Para no usar la respuesta de un filtro que ya se cambio.
  int _consulta = 0;

  @override
  bool esActiva(EstadisticasPantalla pantalla) => pantalla.activa;

  @override
  Future<void> recargar() => _cargar();

  Future<void> _cargar({bool limpiar = false}) async {
    final consulta = ++_consulta;
    setState(() {
      if (limpiar) _datos = null;
      _error = null;
    });
    final hoy = DateTime.now();
    try {
      if (_areas.isEmpty) _areas = await widget.api.obtenerAreas();
      final datos = await widget.api.obtenerTableros(
        desde: DateTime(hoy.year, hoy.month, hoy.day - (_dias - 1)),
        hasta: hoy,
        areaId: _areaId,
      );
      if (mounted && consulta == _consulta) setState(() => _datos = datos);
    } on ErrorApi catch (e) {
      if (mounted && consulta == _consulta) setState(() => _error = e);
    }
  }

  void _filtrar(VoidCallback cambio) {
    cambio();
    _cargar(limpiar: true);
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FiltroOpciones<int>(
                  opciones: const [(1, 'Hoy'), (7, '7 días'), (30, '30 días'), (90, '90 días')],
                  elegida: _dias,
                  alElegir: (d) => _filtrar(() => _dias = d),
                ),
                FiltroOpciones<int?>(
                  opciones: [(null, 'Todas las áreas'), for (final a in _areas) (a.id, a.nombre)],
                  elegida: _areaId,
                  alElegir: (a) => _filtrar(() => _areaId = a),
                ),
              ],
            ),
          ),
          Expanded(child: _contenido()),
        ],
      );

  Widget _contenido() {
    final datos = _datos;
    if (datos == null && _error == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _cargar,
      child: datos == null
          ? VistaError(error: _error!, alReintentar: _cargar)
          : ListView(
              key: const Key('lista-estadisticas'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                if (_error != null) AvisoSinActualizar(error: _error!),
                ..._tarjetas(datos.tarjetas),
                if (datos.totalVerificaciones == 0)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No hay verificaciones en este periodo. Pruebe con uno más amplio.'),
                  )
                else
                  ..._graficas(datos),
              ],
            ),
    );
  }

  // Todos los periodos de esta pantalla terminan hoy, asi que las tarjetas siempre son de hoy.
  List<Widget> _tarjetas(Tarjetas t) => [
        Row(
          children: [
            Expanded(child: Cifra(valor: '${t.verificaciones}', texto: 'verificaciones hoy')),
            Expanded(child: Cifra(valor: porcentaje(t.porcentaje), texto: 'cumplimiento hoy')),
          ],
        ),
        SizedBox(
          width: double.infinity,
          child: Cifra(
            valor: '${t.pendientes} de ${t.empleadosActivos}',
            texto: 'no han pasado el chequeo hoy',
            nota: '${t.sinVerificar} sin verificarse · ${t.noHanCumplido} no han cumplido',
          ),
        ),
      ];

  List<Widget> _graficas(Tableros t) {
    final horas = t.porHora.where((h) => h.porcentaje != null).toList();
    final horaMasBaja = horas.length < 2 ? null : horas.reduce((a, b) => a.porcentaje! <= b.porcentaje! ? a : b);
    // Igual que en el panel: solo se senala una prenda si domina (60 % o mas y sin empate).
    final primera = t.faltas.length > 1 && t.faltas[0].veces > t.faltas[1].veces ? t.faltas.first : null;
    final domina = primera != null && primera.porcentajeDeIncumplimientos >= 60 ? primera : null;

    return [
      _Bloque(
        titulo: 'Cumplimiento del periodo',
        hijos: [
          Text(porcentaje(t.porcentajeTotal), style: Theme.of(context).textTheme.headlineMedium),
          Text('${t.totalVerificaciones} verificaciones · ${t.totalIncumplimientos} no cumplieron'),
        ],
      ),
      if (t.porDia.length > 1)
        _Bloque(
          titulo: 'Cumplimiento por día',
          nota: 'Toque la gráfica para leer cada día. Los días sin verificaciones quedan en blanco.',
          hijos: [
            GraficaPorcentaje(
              puntos: t.porDia,
              enLinea: true,
              columna: 'Día',
              ejeX: (p) => diaYMes(DateTime.parse(p.etiqueta)),
              nombre: (p) => diaCorto(DateTime.parse(p.etiqueta)),
            ),
          ],
        ),
      _Bloque(
        titulo: 'Qué prenda falta más',
        nota: t.totalIncumplimientos == 0
            ? 'No hubo incumplimientos en este periodo.'
            : 'En qué parte de los ${t.totalIncumplimientos} incumplimientos faltó cada prenda. '
                'En uno pueden faltar varias.',
        hijos: [
          if (t.totalIncumplimientos > 0)
            for (final f in t.faltas)
              BarraPorcentaje(
                etiqueta: f.clase,
                valor: f.porcentajeDeIncumplimientos,
                detalle: 'faltó ${f.veces} ${f.veces == 1 ? 'vez' : 'veces'}',
                color: colorDato,
              ),
          if (domina != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Lo que más falta es ${domina.clase}. Conviene revisar primero si hay suficientes.'),
            ),
        ],
      ),
      _Bloque(
        titulo: 'Cumplimiento por área',
        hijos: [
          for (final a in t.porArea)
            BarraPorcentaje(
              etiqueta: a.etiqueta,
              valor: a.porcentaje,
              detalle: '${a.cumplen} de ${a.verificaciones} cumplieron',
              color: colorDato,
            ),
        ],
      ),
      _Bloque(
        titulo: 'Cumplimiento por hora del día',
        nota: horaMasBaja == null
            ? 'Para ver si baja al final del turno.'
            : 'Hora más baja: ${horaMasBaja.etiqueta}:00 (${porcentaje(horaMasBaja.porcentaje)}).',
        hijos: [
          GraficaPorcentaje(
            puntos: t.porHora,
            columna: 'Hora',
            ejeX: (p) => p.etiqueta,
            nombre: (p) => '${p.etiqueta}:00',
          ),
        ],
      ),
      _Bloque(
        titulo: 'Cumplimiento por empleado',
        nota: 'Del menor al mayor. Un día con incidencia es aquel en que al menos una verificación no cumplió.',
        hijos: [
          for (final e in t.empleados)
            BarraPorcentaje(
              etiqueta: '${e.nombre} (${e.numeroEmpleado})',
              valor: e.porcentaje,
              color: colorDato,
              detalle: e.verificaciones == 0
                  ? '${e.area} · no se verificó en este periodo'
                  : '${e.area} · ${e.cumplen} de ${e.verificaciones} cumplieron · '
                      '${e.diasConIncidencia} ${e.diasConIncidencia == 1 ? 'día' : 'días'} con incidencia',
            ),
        ],
      ),
    ];
  }
}

class _Bloque extends StatelessWidget {
  const _Bloque({required this.titulo, this.nota, required this.hijos});

  final String titulo;
  final String? nota;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: tema.textTheme.titleMedium),
            if (nota != null) Text(nota!, style: tema.textTheme.bodySmall),
            const SizedBox(height: 8),
            ...hijos,
          ],
        ),
      ),
    );
  }
}
