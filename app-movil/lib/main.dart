import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api/cliente_api.dart';
import 'configuracion.dart';
import 'pantallas/acceso_pantalla.dart';
import 'pantallas/inicio_pantalla.dart';
import 'pantallas/splash_pantalla.dart';
import 'sesion.dart';

/// Cuanto dura el splash desde que se abre la app (decision del usuario).
const duracionSplash = Duration(seconds: 3);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Configuracion config;
  try {
    config = await Configuracion.cargar();
  } catch (e) {
    // Sin configuracion valida no hay a quien hablarle: se dice que falta, en vez de fallar en blanco.
    runApp(_ErrorDeConfiguracion(mensaje: '$e'));
    return;
  }

  final sesion = Sesion(ClienteApi(config));
  await sesion.restaurar();
  final falta = duracionSplash - await _tiempoDesdeQueAbrio();
  runApp(HigieneApp(sesion: sesion, splash: falta.isNegative ? Duration.zero : falta));
}

/// Cuanto lleva abierta la app, contado desde que Android la arranco (MainActivity.kt): el splash
/// nativo cubre la carga y la pantalla de Flutter completa los 3 s. Si no se puede saber, cero
/// (el logo se queda los 3 s completos).
Future<Duration> _tiempoDesdeQueAbrio() async {
  try {
    final ms = await const MethodChannel('higiene/arranque').invokeMethod<int>('msDesdeInicio');
    return Duration(milliseconds: ms ?? 0);
  } catch (_) {
    return Duration.zero;
  }
}

/// Color del panel web (azul petroleo), para que la app y el panel se vean de la misma familia.
const colorMarca = Color(0xFF0B5D7A);

ThemeData temaDeLaApp() => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: colorMarca),
      useMaterial3: true,
    );

class HigieneApp extends StatefulWidget {
  const HigieneApp({super.key, required this.sesion, this.splash = Duration.zero});

  final Sesion sesion;

  /// Cuanto tiempo mas se muestra el logo antes de entrar. Cero (las pruebas): directo a la app.
  final Duration splash;

  @override
  State<HigieneApp> createState() => _HigieneAppState();
}

class _HigieneAppState extends State<HigieneApp> {
  late bool _enSplash = widget.splash > Duration.zero;

  @override
  void initState() {
    super.initState();
    if (_enSplash) {
      Future.delayed(widget.splash, () {
        if (mounted) setState(() => _enSplash = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sesion = widget.sesion;
    return MaterialApp(
      title: 'Higiene',
      debugShowCheckedModeBanner: false,
      theme: temaDeLaApp(),
      // Textos del sistema (botones de dialogos, etc.) en espanol de Mexico.
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Con sesion: inicio. Sin sesion: acceso. Cambia sola al entrar o al cerrar sesion.
      // Primero el logo (splash); luego, con sesion: inicio; sin sesion: acceso. Cambia sola al
      // entrar o al cerrar sesion.
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        child: _enSplash
            ? const SplashPantalla(key: ValueKey('splash'))
            : ListenableBuilder(
                key: const ValueKey('app'),
                listenable: sesion,
                builder: (_, _) => sesion.iniciada
                    ? InicioPantalla(key: ValueKey(sesion.empleado!.numeroEmpleado), sesion: sesion)
                    : AccesoPantalla(key: const ValueKey('acceso'), sesion: sesion),
              ),
      ),
    );
  }
}

class _ErrorDeConfiguracion extends StatelessWidget {
  const _ErrorDeConfiguracion({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: temaDeLaApp(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('La app no está bien configurada.\n\n$mensaje', textAlign: TextAlign.center),
            ),
          ),
        ),
      );
}
