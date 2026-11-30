import 'package:flutter/material.dart';

import '../sesion.dart';
import 'historial_pantalla.dart';
import 'supervision_pantalla.dart';
import 'verificar_pantalla.dart';

/// Pantalla principal con la navegacion inferior: Mi historial, Supervision y Verificar.
class InicioPantalla extends StatefulWidget {
  const InicioPantalla({super.key, required this.sesion});

  final Sesion sesion;

  @override
  State<InicioPantalla> createState() => _InicioPantallaState();
}

class _InicioPantallaState extends State<InicioPantalla> {
  int _seccion = 0;

  static const _titulos = ['Mi historial', 'Supervisión', 'Verificar'];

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
    return Scaffold(
      appBar: AppBar(
        title: Text(_titulos[_seccion]),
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
                  subtitle: Text('${empleado.numeroEmpleado} · ${empleado.areaNombre}'),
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
      // IndexedStack conserva cada seccion al cambiar de pestaña (no se recarga).
      body: IndexedStack(
        index: _seccion,
        children: [
          HistorialPantalla(sesion: widget.sesion),
          SupervisionPantalla(api: widget.sesion.api),
          // La camara solo se enciende mientras esta pestaña esta a la vista.
          VerificarPantalla(sesion: widget.sesion, activa: _seccion == 2),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _seccion,
        onDestinationSelected: (i) => setState(() => _seccion = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.history_outlined), selectedIcon: Icon(Icons.history), label: 'Mi historial'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Supervisión'),
          NavigationDestination(icon: Icon(Icons.photo_camera_outlined), selectedIcon: Icon(Icons.photo_camera), label: 'Verificar'),
        ],
      ),
    );
  }
}
