import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:higiene_movil/main.dart';
import 'package:higiene_movil/sesion.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('acceso -> inicio con tres secciones -> cerrar sesion', (tester) async {
    final sesion = Sesion(apiFalsa());
    await tester.pumpWidget(HigieneApp(sesion: sesion));

    await tester.enterText(find.byType(TextField), '1001');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    // Inicio: navegacion inferior con las tres secciones.
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final seccion in ['Mi historial', 'Supervisión', 'Verificar']) {
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(seccion)), findsOneWidget);
    }
    expect(find.text('Ana Lopez Ruiz'), findsOneWidget);

    await tester.tap(find.text('Supervisión'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Supervisión'), findsOneWidget);

    // Cerrar sesion (con confirmacion) regresa al acceso.
    await tester.tap(find.byTooltip('Mi cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('la API no responde: mensaje claro y boton para reintentar', (tester) async {
    final sesion = Sesion(apiFalsa(caida: true));
    await tester.pumpWidget(HigieneApp(sesion: sesion));

    await tester.enterText(find.byType(TextField), '1001');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No se pudo conectar con el servidor'), findsOneWidget);
    expect(find.byIcon(Icons.wifi_off), findsOneWidget);
    expect(find.text('Intentar de nuevo'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('numero que no existe: lo dice y no entra', (tester) async {
    final sesion = Sesion(apiFalsa());
    await tester.pumpWidget(HigieneApp(sesion: sesion));

    await tester.enterText(find.byType(TextField), '9999');
    await tester.testTextInput.receiveAction(TextInputAction.go); // Enter del teclado
    await tester.pumpAndSettle();

    expect(find.textContaining('No existe el número de empleado 9999'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('el campo solo acepta digitos', (tester) async {
    await tester.pumpWidget(HigieneApp(sesion: Sesion(apiFalsa())));
    await tester.enterText(find.byType(TextField), '12ab34');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '1234');
  });
}
