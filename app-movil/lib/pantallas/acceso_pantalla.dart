import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/cliente_api.dart';
import '../sesion.dart';

/// Pantalla de acceso: solo el numero de empleado, sin contrasena.
class AccesoPantalla extends StatefulWidget {
  const AccesoPantalla({super.key, required this.sesion});

  final Sesion sesion;

  @override
  State<AccesoPantalla> createState() => _AccesoPantallaState();
}

class _AccesoPantallaState extends State<AccesoPantalla> {
  final _numero = TextEditingController();
  bool _cargando = false;
  String? _error;
  bool _sinConexion = false;

  @override
  void initState() {
    super.initState();
    _error = widget.sesion.avisoAlSalir; // p. ej. "Su número está dado de baja"
  }

  @override
  void dispose() {
    _numero.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_cargando) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await widget.sesion.entrar(_numero.text);
      // Si entro, la app cambia sola a la pantalla de inicio (escucha a la sesion).
    } on ErrorApi catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _sinConexion = e.tipo == TipoErrorApi.sinConexion;
      });
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.verified_user_outlined, size: 72, color: tema.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text('Higiene', textAlign: TextAlign.center, style: tema.textTheme.headlineLarge),
                  const SizedBox(height: 8),
                  Text(
                    'Escriba su número de empleado. No hace falta contraseña.',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _numero,
                    autofocus: true,
                    enabled: !_cargando,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.go,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                    textAlign: TextAlign.center,
                    style: tema.textTheme.headlineMedium?.copyWith(letterSpacing: 6),
                    decoration: const InputDecoration(
                      labelText: 'Número de empleado',
                      hintText: '0000',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _entrar(),
                  ),
                  const SizedBox(height: 16),
                  // El mensaje se anuncia a los lectores de pantalla en cuanto aparece.
                  if (_error != null)
                    Semantics(
                      liveRegion: true,
                      child: _MensajeError(mensaje: _error!, sinConexion: _sinConexion),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _cargando ? null : _entrar,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    child: _cargando
                        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                        : Text(_sinConexion ? 'Intentar de nuevo' : 'Entrar', style: const TextStyle(fontSize: 18)),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Servidor: ${widget.sesion.api.config.urlApi}',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MensajeError extends StatelessWidget {
  const _MensajeError({required this.mensaje, required this.sinConexion});

  final String mensaje;
  final bool sinConexion;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colores.errorContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(sinConexion ? Icons.wifi_off : Icons.error_outline, color: colores.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(child: Text(mensaje, style: TextStyle(color: colores.onErrorContainer))),
        ],
      ),
    );
  }
}
