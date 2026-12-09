import 'package:flutter/material.dart';

import '../sesion.dart';
import 'estadisticas_pantalla.dart';
import 'historial_pantalla.dart';
import 'registros_pantalla.dart';
import 'supervision_pantalla.dart';
import 'verificar_pantalla.dart';

enum _Seccion {
  supervision('Supervisión', Icons.groups_outlined, Icons.groups),
  registros('Registros', Icons.photo_library_outlined, Icons.photo_library),
  estadisticas('Estadísticas', Icons.bar_chart_outlined, Icons.bar_chart),
  verificar('Verificar', Icons.photo_camera_outlined, Icons.photo_camera),
  historial('Mi historial', Icons.history_outlined, Icons.history);

  const _Seccion(this.titulo, this.icono, this.iconoElegida);

  final String titulo;
  final IconData icono;
  final IconData iconoElegida;
}

/// Pantalla principal. El supervisor tiene las cinco secciones con su navegacion inferior; los demas
/// solo ven Mi historial.
class InicioPantalla extends StatefulWidget {
  const InicioPantalla({super.key, required this.sesion});

  final Sesion sesion;

  @override
  State<InicioPantalla> createState() => _InicioPantallaState();
}

class _InicioPantallaState extends State<InicioPantalla> {
  _Seccion _seccion = _Seccion.supervision;

  @override
  void initState() {
    super.initState();
    widget.sesion.actualizar(); // en segundo plano: revisa que el numero siga activo
  }

  Future<void> _confirmarSalida() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text('La próxima vez tendrá que escribir su número de empleado.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(contexto, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(contexto, true), child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (salir == true) await widget.sesion.cerrarSesion();
  }

  @override
  Widget build(BuildContext context) {
    final empleado = widget.sesion.empleado!;
    final secciones = empleado.esSupervisor ? _Seccion.values : const [_Seccion.historial];
    // Si le quitaron el permiso mientras usaba la app, su seccion pudo desaparecer.
    final actual = secciones.contains(_seccion) ? _seccion : secciones.first;
    return Scaffold(
      appBar: AppBar(
        title: Text(actual.titulo),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Mi cuenta',
            icon: CircleAvatar(child: Text(empleado.nombre.characters.first)),
            onSelected: (opcion) {
              if (opcion == 'salir') _confirmarSalida();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(empleado.nombre),
                  subtitle: Text('${empleado.numeroEmpleado} · ${empleado.areaNombre}${empleado.esSupervisor ? ' · Supervisor' : ''}'),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'salir',
                child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.logout), title: Text('Cerrar sesión')),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      // IndexedStack conserva cada seccion al cambiar de pestaña (filtros y posicion); los datos se
      // recargan al entrar. TickerMode detiene las animaciones de las que no se ven.
      body: IndexedStack(
        index: secciones.indexOf(actual),
        children: [
          for (final s in secciones)
            TickerMode(key: ValueKey(s), enabled: s == actual, child: _pantalla(s, activa: s == actual)),
        ],
      ),
      // Con una sola seccion no hay a donde navegar.
      bottomNavigationBar: secciones.length == 1
          ? null
          : NavigationBar(
              selectedIndex: secciones.indexOf(actual),
              onDestinationSelected: (i) => setState(() => _seccion = secciones[i]),
              destinations: [
                for (final s in secciones)
                  NavigationDestination(icon: Icon(s.icono), selectedIcon: Icon(s.iconoElegida), label: s.titulo),
              ],
            ),
    );
  }

  Widget _pantalla(_Seccion seccion, {required bool activa}) => switch (seccion) {
        _Seccion.supervision => SupervisionPantalla(api: widget.sesion.api, activa: activa),
        _Seccion.registros => RegistrosPantalla(api: widget.sesion.api, activa: activa),
        _Seccion.estadisticas => EstadisticasPantalla(api: widget.sesion.api, activa: activa),
        // La camara solo se enciende mientras esta pestaña esta a la vista.
        _Seccion.verificar => VerificarPantalla(sesion: widget.sesion, activa: activa),
        _Seccion.historial => HistorialPantalla(sesion: widget.sesion, activa: activa),
      };
}
