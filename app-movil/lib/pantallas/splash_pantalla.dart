import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Continuacion del splash nativo de Android: el mismo logo (la foto original, con su fondo negro),
/// en el mismo lugar y del mismo tamano, para que el cambio de uno a otro no se note. Se queda
/// hasta completar los 3 segundos desde que se abrio la app (decision del usuario).
///
/// Tamano: Android 12+ dibuja el icono del splash algo mas grande que sus 240 dp nominales; se midio
/// en el emulador (el dibujo ocupa 374 px en el splash nativo) y 168 dp lo iguala.
class SplashPantalla extends StatelessWidget {
  const SplashPantalla({super.key});

  static const anchoLogo = 168.0;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light, // iconos de la barra de estado en blanco sobre el negro
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Image.asset(
            'assets/splash/logo_splash.jpg',
            width: anchoLogo,
            semanticLabel: 'Marisquería El Chalán',
          ),
        ),
      ),
    );
  }
}
