import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:higiene_movil/main.dart';
import 'package:higiene_movil/sesion.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo.dart';

/// La lista principal de una seccion (hay otras listas dentro, como la de filtros).
Finder _lista(String clave) =>
    find.descendant(of: find.byKey(Key(clave)), matching: find.byType(Scrollable)).first;

Future<Sesion> entrarComo1001(WidgetTester tester) => entrarComo(tester, '1001');

Future<Sesion> entrarComoSupervisor(WidgetTester tester) => entrarComo(tester, '3003');

Future<Sesion> entrarComo(WidgetTester tester, String numero) async {
  final sesion = Sesion(apiFalsa());
  await tester.pumpWidget(HigieneApp(sesion: sesion));
  await tester.enterText(find.byType(TextField), numero);
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
  return sesion;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('un empleado que no es supervisor solo ve su historial', (tester) async {
    await entrarComo1001(tester);
    expect(find.text('Mi historial'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Registros'), findsNothing);
  });

  testWidgets('supervisor: inicio con cinco secciones -> cerrar sesion', (tester) async {
    await entrarComoSupervisor(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    for (final seccion in ['Supervisión', 'Registros', 'Estadísticas', 'Verificar', 'Mi historial']) {
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(seccion)), findsOneWidget);
    }

    await tester.tap(find.byTooltip('Mi cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Diego Flores Cruz'), findsOneWidget);
    await tester.tap(find.text('Cerrar sesión').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('Mi historial: racha, hoy en tono amable y lista de verificaciones', (tester) async {
    await entrarComo1001(tester);

    // Racha y mes.
    expect(find.text('3  días seguidos', findRichText: true), findsOneWidget);
    expect(find.textContaining('Este mes: 64 %'), findsOneWidget);

    // Hoy no cumplio: se dice como "todavia puede", no como falta.
    expect(find.text('Hoy le faltó: cubrebocas'), findsOneWidget);
    expect(find.textContaining('todavía puede cumplir hoy'), findsOneWidget);

    // Lista.
    await tester.scrollUntilVisible(find.text('Equipo completo'), 200, scrollable: _lista('lista-historial'));
    expect(find.text('Faltó: mandil'), findsOneWidget);
    expect(find.text('Equipo completo'), findsOneWidget);

    // Al tocar una, abre su detalle (con la imagen y las prendas).
    await tester.tap(find.text('Faltó: mandil'));
    await tester.pumpAndSettle();
    expect(find.text('Puede acercar la foto con dos dedos.'), findsOneWidget);
    expect(find.text('Su área la exige'), findsNWidgets(3));
  });

  testWidgets('Supervision: pendientes primero y filtro por area', (tester) async {
    await entrarComoSupervisor(tester);

    expect(find.text('1 de 4'), findsOneWidget); // ya pasaron
    expect(find.text('Sofia Castro Nunez'), findsOneWidget);
    expect(find.textContaining('Le faltó gorra'), findsOneWidget);
    expect(find.text('Lucia Herrera Vega'), findsOneWidget);

    // Filtro de area: solo Cocina.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Cocina'));
    await tester.pumpAndSettle();
    expect(find.text('Sofia Castro Nunez'), findsNothing);
    expect(find.text('Lucia Herrera Vega'), findsOneWidget);
  });

  testWidgets('Registros: de todos, filtro, ver mas y detalle con la persona', (tester) async {
    await entrarComoSupervisor(tester);
    await tester.tap(find.text('Registros'));
    await tester.pumpAndSettle();
    expect(find.text('2 registros'), findsOneWidget);
    expect(find.text('Ana Lopez Ruiz'), findsOneWidget);

    final lista = _lista('lista-registros');
    await tester.scrollUntilVisible(find.text('Ver más'), 100, scrollable: lista);
    await tester.tap(find.text('Ver más'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Carlos Medina Soto'), 100, scrollable: lista);
    expect(find.text('Ver más'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'No cumplió'));
    await tester.pumpAndSettle();
    expect(find.text('1 registro'), findsOneWidget);
    expect(find.text('Carlos Medina Soto'), findsNothing);

    await tester.tap(find.text('Ana Lopez Ruiz'));
    await tester.pumpAndSettle();
    expect(find.text('1001 · Cocina'), findsOneWidget);
    expect(find.text('Puede acercar la foto con dos dedos.'), findsOneWidget);
  });

  testWidgets('Registros se recarga al volver a entrar', (tester) async {
    await entrarComoSupervisor(tester);
    await tester.tap(find.text('Registros'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supervisión'));
    await tester.pumpAndSettle();
    ultimaSolicitud = null;
    await tester.tap(find.text('Registros'));
    await tester.pumpAndSettle();
    expect(ultimaSolicitud?.url.path, '/api/verificaciones');
  });

  testWidgets('Estadisticas: tarjetas, graficas y filtro', (tester) async {
    await entrarComoSupervisor(tester);
    await tester.tap(find.text('Estadísticas'));
    await tester.pumpAndSettle();
    expect(find.text('6 de 8'), findsOneWidget); // no han pasado

    final lista = _lista('lista-estadisticas');
    await tester.scrollUntilVisible(find.text('48 %'), 200, scrollable: lista); // (112-58)/112
    await tester.scrollUntilVisible(find.textContaining('domingo 29 nov: 60 %'), 200, scrollable: lista);
    await tester.scrollUntilVisible(find.textContaining('Hora más baja: 20:00'), 200, scrollable: lista);
    await tester.scrollUntilVisible(find.textContaining('2 días con incidencia'), 200, scrollable: lista);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Cocina'));
    await tester.pumpAndSettle();
    expect(ultimaSolicitud!.url.queryParameters['areaId'], '1');
  });

  testWidgets('Verificar: numero que no existe y numero dado de baja', (tester) async {
    await entrarComoSupervisor(tester);
    await tester.tap(find.text('Verificar'));
    await tester.pumpAndSettle();

    final campo = find.widgetWithText(TextField, 'Número de la persona a verificar');
    await tester.enterText(campo, '9999');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No existe el número de empleado 9999'), findsOneWidget);

    await tester.enterText(campo, '2002');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('dado de baja'), findsOneWidget);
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
    await tester.pumpWidget(HigieneApp(sesion: Sesion(apiFalsa())));
    await tester.enterText(find.byType(TextField), '9999');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.textContaining('No existe el número de empleado 9999'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('el campo solo acepta digitos', (tester) async {
    await tester.pumpWidget(HigieneApp(sesion: Sesion(apiFalsa())));
    await tester.enterText(find.byType(TextField), '12ab34');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '1234');
  });

  testWidgets('splash: muestra el logo el tiempo pedido y luego entra', (tester) async {
    await tester.pumpWidget(HigieneApp(sesion: Sesion(apiFalsa()), splash: const Duration(seconds: 3)));
    expect(find.bySemanticsLabel('Marisquería El Chalán'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.byType(TextField), findsNothing, reason: 'antes de los 3 s sigue el logo');

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Marisquería El Chalán'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });
}
