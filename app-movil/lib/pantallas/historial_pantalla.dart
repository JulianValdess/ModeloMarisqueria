import 'package:flutter/material.dart';

import '../modelos/empleado.dart';
import 'seccion_pendiente.dart';

/// Mi historial: por ahora muestra quien es y que le exige su area.
/// Pendiente: racha, cumplimiento del mes y lista de verificaciones (GET .../resumen y .../verificaciones).
class HistorialPantalla extends StatelessWidget {
  const HistorialPantalla({super.key, required this.empleado});

  final Empleado empleado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SeccionPendiente(
      icono: Icons.history,
      texto: 'Aquí verá su racha de días cumpliendo, su cumplimiento del mes y sus verificaciones.',
      arriba: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(empleado.nombre, style: tema.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('${empleado.numeroEmpleado} · ${empleado.puesto} · ${empleado.areaNombre}'),
              const SizedBox(height: 12),
              Text('Su área exige:', style: tema.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final prenda in empleado.requisitos)
                    Chip(avatar: const Icon(Icons.check, size: 18), label: Text(prenda)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
