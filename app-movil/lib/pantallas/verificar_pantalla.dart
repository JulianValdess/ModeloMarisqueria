import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../api/cliente_api.dart';
import '../modelos/empleado.dart';
import '../modelos/historial.dart';
import '../sesion.dart';
import 'comunes.dart';

/// Verificar en piso: revisiones a media jornada, fuera de la estacion fija (alguien pasa el
/// chequeo con todo puesto y luego se quita el cubrebocas). Numero -> camara -> 5 fotos ->
/// POST /api/verificaciones -> resultado en pantalla y en voz.
class VerificarPantalla extends StatefulWidget {
  const VerificarPantalla({super.key, required this.sesion, required this.activa});

  final Sesion sesion;

  /// Si la pestaña esta a la vista. Al salir de ella se apaga la camara.
  final bool activa;

  @override
  State<VerificarPantalla> createState() => _VerificarPantallaState();
}

enum _Paso { numero, camara, enviando, resultado }

class _VerificarPantallaState extends State<VerificarPantalla> with WidgetsBindingObserver {
  static const _cuadros = 5;
  static const _duracionRafaga = Duration(seconds: 2);

  final _numero = TextEditingController();
  final _voz = FlutterTts();

  _Paso _paso = _Paso.numero;
  Empleado? _empleado;
  bool _buscando = false;
  String? _error;

  CameraController? _camara;
  List<CameraDescription> _camaras = [];
  int _indiceCamara = 0;
  bool _abriendoCamara = false;
  int? _cuenta; // 3, 2, 1 antes de la rafaga
  int? _fotoActual; // 1 a 5 durante la rafaga

  ResultadoVerificacion? _resultado;

  ClienteApi get _api => widget.sesion.api;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Si el telefono no tiene voz en espanol instalada (pasa en emuladores o sin internet), se
    // avisa como arreglarlo en vez de quedarse callado sin explicacion.
    _voz.setErrorHandler((_) => _avisarSinVoz());
  }

  void _avisarSinVoz() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      duration: Duration(seconds: 6),
      content: Text('No se pudo leer el resultado en voz alta. Instale la voz en español en '
          'Ajustes > Accesibilidad > Texto a voz.'),
    ));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _numero.dispose();
    _camara?.dispose();
    _voz.stop();
    super.dispose();
  }

  // ---------- Camara: solo encendida mientras se usa ----------

  @override
  void didUpdateWidget(VerificarPantalla anterior) {
    super.didUpdateWidget(anterior);
    if (!widget.activa && anterior.activa) _soltarCamara();
    if (widget.activa && !anterior.activa && _paso == _Paso.camara) _abrirCamara();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.inactive || estado == AppLifecycleState.paused) {
      _soltarCamara();
    } else if (estado == AppLifecycleState.resumed && widget.activa && _paso == _Paso.camara) {
      _abrirCamara();
    }
  }

  Future<void> _soltarCamara() async {
    final camara = _camara;
    _camara = null;
    if (mounted) setState(() {});
    await camara?.dispose();
  }

  Future<void> _abrirCamara() async {
    if (_abriendoCamara || _camara != null) return;
    setState(() {
      _abriendoCamara = true;
      _error = null;
    });
    try {
      if (_camaras.isEmpty) {
        _camaras = await availableCameras();
        // Por omision la de atras: quien verifica apunta a la otra persona.
        final atras = _camaras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
        _indiceCamara = atras >= 0 ? atras : 0;
      }
      if (_camaras.isEmpty) {
        setState(() => _error = 'Este teléfono no tiene cámara.');
        return;
      }
      final camara = CameraController(_camaras[_indiceCamara], ResolutionPreset.high,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await camara.initialize();
      if (!mounted || !widget.activa || _paso != _Paso.camara) {
        await camara.dispose();
        return;
      }
      setState(() => _camara = camara);
    } on CameraException catch (e) {
      setState(() => _error = e.code.contains('AccessDenied')
          ? 'La app no tiene permiso para usar la cámara. Permítalo en Ajustes > Apps > Higiene > Permisos.'
          : 'No se pudo abrir la cámara (${e.description ?? e.code}).');
    } finally {
      if (mounted) setState(() => _abriendoCamara = false);
    }
  }

  Future<void> _cambiarCamara() async {
    if (_camaras.length < 2) return;
    _indiceCamara = (_indiceCamara + 1) % _camaras.length;
    await _soltarCamara();
    await _abrirCamara();
  }

  // ---------- Pasos ----------

  Future<void> _buscarEmpleado() async {
    final numero = _numero.text.trim();
    if (!RegExp(r'^\d{1,10}$').hasMatch(numero)) {
      setState(() => _error = 'Escriba el número de empleado (solo dígitos).');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _buscando = true;
      _error = null;
    });
    try {
      final empleado = await _api.obtenerEmpleado(numero);
      if (!empleado.activo) {
        setState(() => _error = 'El número $numero está dado de baja: no se puede verificar.');
        return;
      }
      setState(() {
        _empleado = empleado;
        _paso = _Paso.camara;
      });
      await _abrirCamara();
    } on ErrorApi catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  /// Cuenta regresiva de 3 y rafaga de 5 fotos repartidas en ~2 segundos.
  Future<void> _tomarFotos() async {
    final camara = _camara;
    if (camara == null || _cuenta != null || _fotoActual != null) return;

    for (var n = 3; n > 0; n--) {
      setState(() => _cuenta = n);
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted || _camara != camara) return;
    }
    setState(() => _cuenta = null);

    final fotos = <Uint8List>[];
    final inicio = DateTime.now();
    try {
      for (var i = 0; i < _cuadros; i++) {
        // Repartidas en el tiempo; si la camara es lenta, se toman en cuanto se puede.
        final momento = inicio.add(_duracionRafaga * (i / (_cuadros - 1)));
        final espera = momento.difference(DateTime.now());
        if (espera > Duration.zero) await Future<void>.delayed(espera);
        if (!mounted || _camara != camara) return;
        setState(() => _fotoActual = i + 1);
        final archivo = await camara.takePicture();
        fotos.add(await archivo.readAsBytes());
        unawaited(File(archivo.path).delete().catchError((_) => File(archivo.path))); // no dejar fotos en el telefono
        HapticFeedback.lightImpact();
      }
    } on CameraException catch (e) {
      setState(() {
        _fotoActual = null;
        _error = 'No se pudieron tomar las fotos (${e.description ?? e.code}). Intente de nuevo.';
      });
      return;
    }

    setState(() {
      _fotoActual = null;
      _paso = _Paso.enviando;
    });
    await _soltarCamara();
    await _enviar(fotos);
  }

  Future<void> _enviar(List<Uint8List> fotos) async {
    final yo = widget.sesion.empleado!;
    try {
      final resultado = await _api.verificar(
        numeroEmpleado: _empleado!.numeroEmpleado,
        dispositivo: 'App móvil · revisó ${yo.numeroEmpleado}',
        imagenes: fotos,
      );
      if (!mounted) return;
      setState(() {
        _resultado = resultado;
        _paso = _Paso.resultado;
      });
      await _hablar(resultado.mensajeVoz);
    } on ErrorApi catch (e) {
      if (!mounted) return;
      // Si el panel RESPONDIO con error (p. ej. 503), no guardo nada. Pero si se corto la conexion
      // a medio envio, el panel pudo guardarla y solo se perdio la respuesta (paso en pruebas al
      // caerse el Wi-Fi): se dice asi, para no repetirla a ciegas.
      final mensaje = e.tipo == TipoErrorApi.sinConexion
          ? 'Se perdió la conexión con el servidor mientras se verificaba. Puede que sí se haya '
              'guardado: revise a ${_empleado!.nombre} en Supervisión antes de repetirla.'
          : e.mensaje;
      setState(() {
        _error = mensaje;
        _paso = _Paso.resultado;
        _resultado = null;
      });
      await _hablar('No se pudo verificar.');
    }
  }

  Future<void> _hablar(String texto) async {
    try {
      final idiomas = ((await _voz.getLanguages) as List<dynamic>? ?? []).cast<String>();
      final idioma = idiomas.contains('es-MX')
          ? 'es-MX'
          : idiomas.firstWhere((i) => i.toLowerCase().startsWith('es'), orElse: () => '');
      if (idioma.isEmpty) {
        _avisarSinVoz(); // el telefono no tiene ninguna voz en espanol
        return;
      }
      await _voz.setLanguage(idioma);
      await _voz.setSpeechRate(0.5);
      await _voz.speak(texto);
    } catch (_) {
      // Sin voz el resultado sigue en pantalla: no es motivo para fallar.
      _avisarSinVoz();
    }
  }

  void _otraPersona() {
    _voz.stop();
    _soltarCamara();
    setState(() {
      _numero.clear();
      _empleado = null;
      _resultado = null;
      _error = null;
      _paso = _Paso.numero;
    });
  }

  Future<void> _repetir() async {
    _voz.stop();
    setState(() {
      _resultado = null;
      _error = null;
      _paso = _Paso.camara;
    });
    await _abrirCamara();
  }

  // ---------- Vista ----------

  @override
  Widget build(BuildContext context) => switch (_paso) {
        _Paso.numero => _vistaNumero(context),
        _Paso.camara => _vistaCamara(context),
        _Paso.enviando => _vistaEnviando(context),
        _Paso.resultado => _vistaResultado(context),
      };

  Widget _vistaNumero(BuildContext context) {
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.photo_camera, size: 56, color: tema.colorScheme.primary),
        const SizedBox(height: 12),
        Text('Revisión en piso', textAlign: TextAlign.center, style: tema.textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'Verifique el equipo de alguien en cualquier momento de la jornada, no solo a la entrada.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _numero,
          enabled: !_buscando,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.go,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          textAlign: TextAlign.center,
          style: tema.textTheme.headlineMedium?.copyWith(letterSpacing: 6),
          decoration: const InputDecoration(
            labelText: 'Número de la persona a verificar',
            hintText: '0000',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => _buscarEmpleado(),
        ),
        const SizedBox(height: 16),
        if (_error != null) Semantics(liveRegion: true, child: _MensajeError(_error!)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _buscando ? null : _buscarEmpleado,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          child: _buscando
              ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
              : const Text('Continuar', style: TextStyle(fontSize: 18)),
        ),
      ],
    );
  }

  Widget _vistaCamara(BuildContext context) {
    final tema = Theme.of(context);
    final empleado = _empleado!;
    final camara = _camara;
    final ocupado = _cuenta != null || _fotoActual != null;

    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.person),
          title: Text(empleado.nombre),
          subtitle: Text('${empleado.areaNombre} · exige ${empleado.requisitos.join(', ')}'),
          trailing: TextButton(onPressed: ocupado ? null : _otraPersona, child: const Text('Cambiar')),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: camara == null || !camara.value.isInitialized
                  ? (_error != null
                      ? _MensajeError(_error!)
                      : const CircularProgressIndicator())
                  : AspectRatio(
                      // La vista previa viene acostada: en vertical se usa la proporcion inversa.
                      aspectRatio: 1 / camara.value.aspectRatio,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CameraPreview(camara),
                            const CustomPaint(painter: _GuiaEncuadre()),
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: double.infinity,
                                color: Colors.black54,
                                padding: const EdgeInsets.all(8),
                                child: const Text('Que se vea de la cadera para arriba',
                                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
                              ),
                            ),
                            if (_cuenta != null)
                              Center(
                                child: Text('$_cuenta',
                                    style: const TextStyle(
                                        fontSize: 120, color: Colors.white, fontWeight: FontWeight.bold,
                                        shadows: [Shadow(blurRadius: 16)])),
                              ),
                            if (_fotoActual != null)
                              Align(
                                alignment: Alignment.topCenter,
                                child: Chip(label: Text('Foto $_fotoActual de $_cuadros · no se mueva')),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Cambiar de cámara',
                onPressed: ocupado || _camaras.length < 2 ? null : _cambiarCamara,
                icon: const Icon(Icons.cameraswitch),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: camara == null || ocupado ? null : _tomarFotos,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  icon: const Icon(Icons.camera),
                  label: Text(ocupado ? 'Tomando fotos…' : 'Tomar $_cuadros fotos', style: tema.textTheme.titleMedium?.copyWith(color: tema.colorScheme.onPrimary)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _vistaEnviando(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Revisando el equipo de ${_empleado!.nombre}…',
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              const Text('Puede tardar unos segundos.'),
            ],
          ),
        ),
      );

  Widget _vistaResultado(BuildContext context) {
    final tema = Theme.of(context);
    final r = _resultado;
    // Los mismos colores que la pantalla de resultado del panel.
    const verde = Color(0xFF198754);
    const rojo = Color(0xFFDC3545);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (r == null) ...[
          // No se pudo verificar (sin red o el servicio de deteccion caido): no se guardo nada.
          const SizedBox(height: 24),
          _MensajeError(_error ?? 'No se pudo verificar.'),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: r.cumple ? verde : rojo, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                Icon(r.cumple ? Icons.check_circle : Icons.cancel, size: 72, color: Colors.white),
                const SizedBox(height: 8),
                Text(r.nombre, textAlign: TextAlign.center, style: tema.textTheme.titleLarge?.copyWith(color: Colors.white)),
                Text(r.cumple ? 'Equipo completo' : 'Falta: ${r.faltanTexto}',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _hablar(r.mensajeVoz),
              icon: const Icon(Icons.volume_up),
              label: const Text('Escuchar otra vez'),
            ),
          ),
          InteractiveViewer(maxScale: 4, child: ImagenVerificacion(url: _api.urlImagen(r.imagenUrl))),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _otraPersona,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.person_search),
          label: const Text('Verificar a otra persona'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _repetir,
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.replay),
          label: Text('Repetir con ${_empleado!.nombre.split(' ').first}'),
        ),
      ],
    );
  }
}

class _MensajeError extends StatelessWidget {
  const _MensajeError(this.mensaje);

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colores.errorContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: colores.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(child: Text(mensaje, style: TextStyle(color: colores.onErrorContainer))),
        ],
      ),
    );
  }
}

/// Silueta de cabeza y hombros hasta la cadera (borde de abajo), para encuadrar.
class _GuiaEncuadre extends CustomPainter {
  const _GuiaEncuadre();

  @override
  void paint(Canvas canvas, Size t) {
    final pincel = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final sombra = Paint()
      ..color = Colors.black38
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;

    final cabeza = Rect.fromCenter(center: Offset(t.width * 0.5, t.height * 0.24), width: t.width * 0.32, height: t.height * 0.29);
    final cuerpo = Path()
      ..moveTo(t.width * 0.13, t.height)
      ..lineTo(t.width * 0.13, t.height * 0.62)
      ..quadraticBezierTo(t.width * 0.13, t.height * 0.46, t.width * 0.35, t.height * 0.43)
      ..quadraticBezierTo(t.width * 0.5, t.height * 0.47, t.width * 0.65, t.height * 0.43)
      ..quadraticBezierTo(t.width * 0.87, t.height * 0.46, t.width * 0.87, t.height * 0.62)
      ..lineTo(t.width * 0.87, t.height);

    for (final p in [sombra, pincel]) {
      canvas.drawOval(cabeza, p);
      canvas.drawPath(cuerpo, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
