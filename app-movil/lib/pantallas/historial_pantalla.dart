import 'dart:async';

import 'package:flutter/material.dart';

import '../api/cliente_api.dart';
import '../formato.dart';
import '../modelos/historial.dart';
import '../sesion.dart';
import 'comunes.dart';
import 'detalle_verificacion_pantalla.dart';

/// Mi historial: seguimiento personal (no vigilancia). Lo primero es la racha y como va hoy;
/// los dias que no cumplio se cuentan como "todavia puede", no como falta.
class HistorialPantalla extends StatefulWidget {
  const HistorialPantalla({super.key, required this.sesion});

  final Sesion sesion;

  @override
  State<HistorialPantalla> createState() => _HistorialPantallaState();
}

class _HistorialPantallaState extends State<HistorialPantalla> {
  ResumenEmpleado? _resumen;
  final List<Verificacion> _verificaciones = [];
  int _pagina = 0;
  bool _hayMas = false;
  bool _cargando = true;
  bool _cargandoMas = false;
  Object? _error;

  ClienteApi get _api => widget.sesion.api;
  String get _numero => widget.sesion.empleado!.numeroEmpleado;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  /// Carga el resumen y la primera pagina. Tambien es el "jalar para actualizar".
  Future<void> _cargar() async {
    setState(() {
      _cargando = _resumen == null;
      _error = null;
    });
    try {
      final (resumen, pagina) = await (_api.obtenerResumen(_numero), _api.obtenerVerificaciones(_numero)).wait;
      if (!mounted) return;
      setState(() {
        _resumen = resumen;
        _verificaciones
          ..clear()
          ..addAll(pagina.elementos);
        _pagina = pagina.pagina;
        _hayMas = pagina.hayMas;
      });
    } on ParallelWaitError<(ResumenEmpleado?, PaginaVerificaciones?), (AsyncError?, AsyncError?)> catch (e) {
      if (mounted) setState(() => _error = e.errors.$1?.error ?? e.errors.$2?.error);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _cargarMas() async {
    setState(() => _cargandoMas = true);
    try {
      final pagina = await _api.obtenerVerificaciones(_numero, pagina: _pagina + 1);
      if (!mounted) return;
      setState(() {
        _verificaciones.addAll(pagina.elementos);
        _pagina = pagina.pagina;
        _hayMas = pagina.hayMas;
      });
    } on ErrorApi catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensaje)));
    } finally {
      if (mounted) setState(() => _cargandoMas = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _cargar,
      child: _error != null && _resumen == null
          ? VistaError(error: _error!, alReintentar: _cargar)
          : ListView(
              key: const Key('lista-historial'),
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) _AvisoSinActualizar(error: _error!),
                _TarjetaRacha(resumen: _resumen!),
                const SizedBox(height: 12),
                _TarjetaHoy(resumen: _resumen!),
                TituloSeccion('Mis verificaciones'),
                if (_verificaciones.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Todavía no tiene verificaciones. Aparecerán aquí después de pasar por la estación.'),
                  ),
                for (final v in _verificaciones)
                  _RenglonVerificacion(
                    verificacion: v,
                    alTocar: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => DetalleVerificacionPantalla(verificacion: v, api: _api),
                    )),
                  ),
                if (_hayMas)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: _cargandoMas
                          ? const CircularProgressIndicator()
                          : OutlinedButton(onPressed: _cargarMas, child: const Text('Ver más')),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// La racha, en grande: lo que dan ganas de abrir la app para ver.
class _TarjetaRacha extends StatelessWidget {
  const _TarjetaRacha({required this.resumen});

  final ResumenEmpleado resumen;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final racha = resumen.rachaDias;
    final mensaje = switch (racha) {
      0 => 'Hoy puede empezar una racha nueva.',
      1 => '¡Buen comienzo! Siga así mañana.',
      < 5 => '¡Va muy bien! Cada día cuenta.',
      _ => '¡Excelente constancia!',
    };
    return Card(
      color: tema.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(Icons.local_fire_department, size: 56, color: tema.colorScheme.primary),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '$racha', style: tema.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
                      TextSpan(text: racha == 1 ? '  día seguido' : '  días seguidos', style: tema.textTheme.titleMedium),
                    ]),
                  ),
                  Text('cumpliendo con su equipo', style: tema.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Text(mensaje),
                  if (resumen.mesPorcentaje != null) ...[
                    const SizedBox(height: 6),
                    Text('Este mes: ${porcentaje(resumen.mesPorcentaje)} '
                        '(${resumen.mesCumplen} de ${resumen.mesVerificaciones})'),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Como va hoy. Si no cumplio, el tono es "todavia puede", con color de aviso y no de error.
class _TarjetaHoy extends StatelessWidget {
  const _TarjetaHoy({required this.resumen});

  final ResumenEmpleado resumen;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final (icono, titulo, texto, fondo) = switch (resumen.hoyEstado) {
      EstadoHoy.paso => (
          Icons.check_circle,
          '¡Hoy ya pasó el chequeo!',
          'Última verificación: ${resumen.hoyUltima == null ? '' : hora(resumen.hoyUltima!)}. Gracias por cuidar la higiene.',
          colores.secondaryContainer,
        ),
      EstadoHoy.noHaCumplido => (
          Icons.info,
          'Hoy le faltó: ${unirConY(resumen.hoyFaltaronEnLaUltima)}',
          'Póngaselo y vuelva a verificarse: todavía puede cumplir hoy.',
          colores.tertiaryContainer,
        ),
      EstadoHoy.sinVerificar => (
          Icons.schedule,
          'Hoy todavía no se verifica',
          'Pase a la estación antes de entrar a la cocina.',
          colores.surfaceContainerHighest,
        ),
    };
    return Card(
      color: fondo,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icono, size: 36),
        title: Text(titulo, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(texto),
      ),
    );
  }
}

class _RenglonVerificacion extends StatelessWidget {
  const _RenglonVerificacion({required this.verificacion, required this.alTocar});

  final Verificacion verificacion;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final v = verificacion;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        onTap: alTocar,
        leading: CircleAvatar(
          backgroundColor: v.cumple ? colores.secondaryContainer : colores.tertiaryContainer,
          child: Icon(v.cumple ? Icons.check : Icons.priority_high,
              color: v.cumple ? colores.onSecondaryContainer : colores.onTertiaryContainer),
        ),
        title: Text(fechaCorta(v.fechaHora)),
        subtitle: Text(v.cumple ? 'Equipo completo' : 'Faltó: ${unirConY(v.faltaron)}'),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _AvisoSinActualizar extends StatelessWidget {
  const _AvisoSinActualizar({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: ListTile(
          leading: const Icon(Icons.wifi_off),
          title: const Text('No se pudo actualizar'),
          subtitle: Text(error is ErrorApi ? (error as ErrorApi).mensaje : '$error'),
        ),
      );
}
