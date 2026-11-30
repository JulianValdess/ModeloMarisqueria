import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api/cliente_api.dart';
import 'configuracion.dart';
import 'pantallas/acceso_pantalla.dart';
import 'pantallas/inicio_pantalla.dart';
import 'sesion.dart';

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
  runApp(HigieneApp(sesion: sesion));
}

/// Color del panel web (azul petroleo), para que la app y el panel se vean de la misma familia.
const colorMarca = Color(0xFF0B5D7A);

ThemeData temaDeLaApp() => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: colorMarca),
      useMaterial3: true,
    );

class HigieneApp extends StatelessWidget {
  const HigieneApp({super.key, required this.sesion});

  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Higiene',
      debugShowCheckedModeBanner: false,
      theme: temaDeLaApp(),
      // Textos del sistema (botones de dialogos, etc.) en espanol de Mexico.
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Con sesion: inicio. Sin sesion: acceso. Cambia sola al entrar o al cerrar sesion.
      home: ListenableBuilder(
        listenable: sesion,
        builder: (_, _) => sesion.iniciada
            ? InicioPantalla(key: ValueKey(sesion.empleado!.numeroEmpleado), sesion: sesion)
            : AccesoPantalla(key: const ValueKey('acceso'), sesion: sesion),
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
