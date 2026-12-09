import 'package:flutter/material.dart';

import '../api/cliente_api.dart';
import '../formato.dart';
import '../modelos/historial.dart';
import '../modelos/supervision.dart';
import 'comunes.dart';
import 'detalle_verificacion_pantalla.dart';

/// Registros (solo supervisor): las verificaciones de todos con su foto, como en el panel.
class RegistrosPantalla extends StatefulWidget {
  const RegistrosPantalla({super.key, required this.api, required this.activa});

  final ClienteApi api;
  final bool activa;

  @override
  State<RegistrosPantalla> createState() => _RegistrosPantallaState();
}

class _RegistrosPantallaState extends State<RegistrosPantalla> with RecargaAlEntrar {
  final _buscador = TextEditingController();
  final List<Registro> _registros = [];
  List<Area> _areas = [];
  int _total = 0;
  int _pagina = 0;
  bool _hayMas = false;
  bool _cargando = true;
  bool _cargandoMas = false;
  Object? _error;

  // Filtros. null = todos.
  int? _dias;
  int? _areaId;
  bool? _cumple;

  /// Numero de la ultima consulta: si se cambia un filtro antes de que llegue la respuesta anterior,
  /// esa respuesta ya no se usa.
  int _consulta = 0;

  @override
  bool esActiva(RegistrosPantalla pantalla) => pantalla.activa;

  @override
  Future<void> recargar() => _cargar();

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  Future<PaginaRegistros> _pedir(int pagina) {
    final hoy = DateTime.now();
    return widget.api.obtenerRegistros(
      desde: _dias == null ? null : DateTime(hoy.year, hoy.month, hoy.day - (_dias! - 1)),
      empleado: _buscador.text,
      areaId: _areaId,
      cumple: _cumple,
      pagina: pagina,
    );
  }

  /// Carga la primera pagina con los filtros actuales.
  Future<void> _cargar({bool limpiar = false}) async {
    final consulta = ++_consulta;
    setState(() {
      if (limpiar) _registros.clear();
      _cargando = _registros.isEmpty;
      _cargandoMas = false;
      _error = null;
    });
    try {
      if (_areas.isEmpty) _areas = await widget.api.obtenerAreas();
      final pagina = await _pedir(1);
      if (!mounted || consulta != _consulta) return;
      setState(() {
        _registros
          ..clear()
          ..addAll(pagina.elementos);
        _tomar(pagina);
      });
    } on ErrorApi catch (e) {
      if (mounted && consulta == _consulta) setState(() => _error = e);
    } finally {
      if (mounted && consulta == _consulta) setState(() => _cargando = false);
    }
  }

  Future<void> _cargarMas() async {
    final consulta = _consulta;
    setState(() => _cargandoMas = true);
    try {
      final pagina = await _pedir(_pagina + 1);
      if (!mounted || consulta != _consulta) return;
      setState(() {
        // Si entro un registro nuevo mientras tanto, las paginas se recorren y alguno se repetiria.
        final yaEstan = _registros.map((r) => r.verificacion.id).toSet();
        _registros.addAll(pagina.elementos.where((r) => !yaEstan.contains(r.verificacion.id)));
        _tomar(pagina);
      });
    } on ErrorApi catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensaje)));
    } finally {
      if (mounted && consulta == _consulta) setState(() => _cargandoMas = false);
    }
  }

  void _tomar(PaginaRegistros p) {
    _total = p.total;
    _pagina = p.pagina;
    _hayMas = p.hayMas;
  }

  void _filtrar(VoidCallback cambio) {
    cambio();
    _cargar(limpiar: true);
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: _filtros()),
          Expanded(child: _lista()),
        ],
      );

  Widget _filtros() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _buscador,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _cargar(limpiar: true),
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              labelText: 'Buscar por nombre o número',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Borrar búsqueda',
                icon: const Icon(Icons.clear),
                onPressed: () => _filtrar(_buscador.clear),
              ),
            ),
          ),
          const SizedBox(height: 4),
          FiltroOpciones<int?>(
            opciones: const [(null, 'Todas las fechas'), (1, 'Hoy'), (7, '7 días'), (30, '30 días')],
            elegida: _dias,
            alElegir: (d) => _filtrar(() => _dias = d),
          ),
          FiltroOpciones<bool?>(
            opciones: const [(null, 'Todos'), (true, 'Cumplió'), (false, 'No cumplió')],
            elegida: _cumple,
            alElegir: (c) => _filtrar(() => _cumple = c),
          ),
          FiltroOpciones<int?>(
            opciones: [(null, 'Todas las áreas'), for (final a in _areas) (a.id, a.nombre)],
            elegida: _areaId,
            alElegir: (a) => _filtrar(() => _areaId = a),
          ),
        ],
      );

  Widget _lista() {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _cargar,
      child: _error != null && _registros.isEmpty
          ? VistaError(error: _error!, alReintentar: _cargar)
          // builder: las fotos se piden conforme se ven, no todas juntas.
          : ListView.builder(
              key: const Key('lista-registros'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: _registros.length + 2,
              itemBuilder: (_, i) {
                if (i == 0) return _encabezado();
                if (i <= _registros.length) return _renglon(_registros[i - 1]);
                return _pie();
              },
            ),
    );
  }

  Widget _encabezado() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) AvisoSinActualizar(error: _error!),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(switch (_total) {
              0 => 'No hay registros con estos filtros.',
              1 => '1 registro',
              _ => '$_total registros',
            }),
          ),
        ],
      );

  Widget _renglon(Registro r) => _RenglonRegistro(
        registro: r,
        urlImagen: widget.api.urlImagen(r.verificacion.imagenUrl),
        alTocar: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => DetalleVerificacionPantalla(verificacion: r.verificacion, api: widget.api, registro: r),
        )),
      );

  Widget _pie() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            if (_hayMas)
              _cargandoMas
                  ? const CircularProgressIndicator()
                  : OutlinedButton(onPressed: _cargarMas, child: const Text('Ver más')),
            const SizedBox(height: 8),
            Text(
              'Las fotos son evidencia de cumplimiento. No se usa reconocimiento facial.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
}

/// Foto en chico, de quien es, cuando y como salio.
class _RenglonRegistro extends StatelessWidget {
  const _RenglonRegistro({required this.registro, required this.urlImagen, required this.alTocar});

  final Registro registro;
  final Uri urlImagen;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final v = registro.verificacion;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Row(
          children: [
            SizedBox(
              width: 84,
              height: 112,
              child: Image.network(
                urlImagen.toString(),
                fit: BoxFit.cover,
                cacheWidth: 252, // se decodifica en chico para no gastar memoria
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => Container(
                  color: colores.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: const Icon(Icons.image_not_supported_outlined),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(registro.nombre,
                        style: tema.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${registro.numeroEmpleado} · ${registro.area}', style: tema.textTheme.bodySmall),
                    Text(fechaCorta(v.fechaHora), style: tema.textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(v.cumple ? Icons.check_circle : Icons.error,
                            size: 18, color: v.cumple ? colores.primary : colores.error),
                        const SizedBox(width: 6),
                        Expanded(child: Text(v.cumple ? 'Equipo completo' : 'Faltó: ${unirConY(v.faltaron)}')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Icon(Icons.chevron_right),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
