import 'dart:math';

import 'package:flutter/material.dart';

import '../modelos/supervision.dart';

/// El mismo color de las graficas del panel (--color-dato). Los textos no lo usan.
const colorDato = Color(0xFF0B7FA8);

/// Porcentaje de cumplimiento (0 a 100) en linea (por dia) o en columnas (por hora). Una sola serie, sin
/// librerias. Al tocar o deslizar el dedo se lee cada valor arriba; lo que no tiene datos queda en blanco
/// (no es lo mismo que 0 %). Abajo, los mismos datos en tabla.
class GraficaPorcentaje extends StatefulWidget {
  const GraficaPorcentaje({
    super.key,
    required this.puntos,
    required this.ejeX,
    required this.nombre,
    required this.columna,
    this.enLinea = false,
  });

  final List<Porcentaje> puntos;

  /// Texto corto para el eje ("24 nov", "08").
  final String Function(Porcentaje) ejeX;

  /// Texto completo para leer un valor ("lunes 24 nov", "08:00").
  final String Function(Porcentaje) nombre;

  /// Encabezado de la tabla ("Día", "Hora").
  final String columna;
  final bool enLinea;

  @override
  State<GraficaPorcentaje> createState() => _GraficaPorcentajeState();
}

class _GraficaPorcentajeState extends State<GraficaPorcentaje> {
  static const _margenIzquierdo = 44.0;

  int? _tocado;

  @override
  void didUpdateWidget(GraficaPorcentaje anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.puntos != widget.puntos) _tocado = null;
  }

  void _tocar(double x, double ancho) {
    final paso = (ancho - _margenIzquierdo) / widget.puntos.length;
    final i = ((x - _margenIzquierdo) / paso).floor().clamp(0, widget.puntos.length - 1);
    if (i != _tocado) setState(() => _tocado = i);
  }

  String _leer(Porcentaje p) => p.porcentaje == null
      ? '${widget.nombre(p)}: sin verificaciones'
      : '${widget.nombre(p)}: ${p.porcentaje!.round()} % (${p.cumplen} de ${p.verificaciones})';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final conDatos = widget.puntos.where((p) => p.porcentaje != null).toList();
    if (conDatos.isEmpty) return const Text('Sin datos en este periodo.');

    final elegido = _tocado ?? widget.puntos.lastIndexOf(conDatos.last);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_leer(widget.puntos[elegido]), style: tema.textTheme.titleSmall),
        const SizedBox(height: 8),
        Semantics(
          label: 'Gráfica de cumplimiento. Los valores están en la tabla de abajo.',
          child: LayoutBuilder(
            builder: (_, medidas) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _tocar(d.localPosition.dx, medidas.maxWidth),
              onHorizontalDragUpdate: (d) => _tocar(d.localPosition.dx, medidas.maxWidth),
              child: CustomPaint(
                size: Size(medidas.maxWidth, 180),
                painter: _Pintor(
                  puntos: widget.puntos,
                  etiquetas: [for (final p in widget.puntos) widget.ejeX(p)],
                  elegido: elegido,
                  enLinea: widget.enLinea,
                  margenIzquierdo: _margenIzquierdo,
                  cuadricula: tema.colorScheme.outlineVariant,
                  fondo: tema.colorScheme.surfaceContainerLow, // el de las tarjetas
                  texto: tema.textTheme.bodySmall!.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text('Ver datos en tabla', style: tema.textTheme.bodyMedium),
          children: [
            Table(
              columnWidths: const {0: FlexColumnWidth(2)},
              children: [
                _fila([widget.columna, 'Cumplieron', '%'], tema.textTheme.titleSmall),
                for (final p in conDatos)
                  _fila([widget.nombre(p), '${p.cumplen} de ${p.verificaciones}', '${p.porcentaje!.round()} %'],
                      tema.textTheme.bodyMedium),
              ],
            ),
          ],
        ),
      ],
    );
  }

  TableRow _fila(List<String> celdas, TextStyle? estilo) => TableRow(
        children: [
          for (final (i, c) in celdas.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(c, style: estilo, textAlign: i == 0 ? TextAlign.start : TextAlign.end),
            ),
        ],
      );
}

class _Pintor extends CustomPainter {
  _Pintor({
    required this.puntos,
    required this.etiquetas,
    required this.elegido,
    required this.enLinea,
    required this.margenIzquierdo,
    required this.cuadricula,
    required this.fondo,
    required this.texto,
  });

  final List<Porcentaje> puntos;
  final List<String> etiquetas;
  final int elegido;
  final bool enLinea;
  final double margenIzquierdo;
  final Color cuadricula;
  final Color fondo;
  final TextStyle texto;

  @override
  void paint(Canvas canvas, Size size) {
    const arriba = 8.0, abajo = 22.0;
    final alto = size.height - arriba - abajo;
    final paso = (size.width - margenIzquierdo) / puntos.length;
    double x(int i) => margenIzquierdo + paso * (i + 0.5);
    double y(double valor) => arriba + alto * (1 - valor / 100);

    // Cuadricula y eje de porcentajes.
    final linea = Paint()
      ..color = cuadricula
      ..strokeWidth = 1;
    for (final v in [0.0, 50.0, 100.0]) {
      canvas.drawLine(Offset(margenIzquierdo, y(v)), Offset(size.width, y(v)), linea);
      final t = _texto('${v.round()} %');
      t.paint(canvas, Offset(margenIzquierdo - 8 - t.width, y(v) - t.height / 2));
    }

    // Eje X: solo las etiquetas que caben sin encimarse.
    final anchoEtiqueta = etiquetas.map((e) => _texto(e).width).reduce(max) + 12;
    final cada = max(1, (anchoEtiqueta / paso).ceil());
    for (var i = 0; i < puntos.length; i += cada) {
      final t = _texto(etiquetas[i]);
      if (x(i) + t.width / 2 > size.width) continue; // se saldria del lienzo
      t.paint(canvas, Offset(x(i) - t.width / 2, size.height - t.height));
    }

    // Guia del valor que se esta leyendo.
    canvas.drawLine(Offset(x(elegido), arriba), Offset(x(elegido), arriba + alto), linea);

    enLinea ? _linea(canvas, x, y) : _columnas(canvas, paso, x, y);
  }

  void _linea(Canvas canvas, double Function(int) x, double Function(double) y) {
    final trazo = Paint()
      ..color = colorDato
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    double? valor(int i) => i < 0 || i >= puntos.length ? null : puntos[i].porcentaje;

    // Solo se unen dias seguidos con datos: un hueco no se rellena.
    for (var i = 1; i < puntos.length; i++) {
      if (valor(i - 1) != null && valor(i) != null) {
        canvas.drawLine(Offset(x(i - 1), y(valor(i - 1)!)), Offset(x(i), y(valor(i)!)), trazo);
      }
    }
    // En periodos largos solo llevan punto el elegido y los dias sueltos (no tienen linea que los muestre).
    for (var i = 0; i < puntos.length; i++) {
      final suelto = valor(i - 1) == null && valor(i + 1) == null;
      if (valor(i) == null || !(puntos.length <= 31 || suelto || i == elegido)) continue;
      final centro = Offset(x(i), y(valor(i)!));
      canvas.drawCircle(centro, i == elegido ? 8 : 6, Paint()..color = fondo);
      canvas.drawCircle(centro, i == elegido ? 6 : 4, Paint()..color = colorDato);
    }
  }

  void _columnas(Canvas canvas, double paso, double Function(int) x, double Function(double) y) {
    final ancho = min(24.0, paso - 2);
    final relleno = Paint()..color = colorDato;
    for (var i = 0; i < puntos.length; i++) {
      final v = puntos[i].porcentaje;
      if (v == null) continue;
      // 0 % lleva una marca delgada, para distinguirlo de "sin datos".
      final tope = min(y(v), y(0) - 2);
      final radio = Radius.circular(min(4, y(0) - tope));
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(x(i) - ancho / 2, tope, x(i) + ancho / 2, y(0), topLeft: radio, topRight: radio),
        relleno,
      );
    }
  }

  TextPainter _texto(String t) =>
      TextPainter(text: TextSpan(text: t, style: texto), textDirection: TextDirection.ltr)..layout();

  @override
  bool shouldRepaint(_Pintor oldDelegate) =>
      oldDelegate.puntos != puntos || oldDelegate.elegido != elegido || oldDelegate.texto != texto;
}
