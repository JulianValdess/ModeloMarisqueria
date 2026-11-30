import 'package:flutter/material.dart';

import 'seccion_pendiente.dart';

/// Supervision. Pendiente: quien ya paso el chequeo hoy y quien no (GET /api/supervision/turno-actual).
class SupervisionPantalla extends StatelessWidget {
  const SupervisionPantalla({super.key});

  @override
  Widget build(BuildContext context) => const SeccionPendiente(
        icono: Icons.groups,
        texto: 'Aquí verá quién ya pasó el chequeo hoy, quién no ha cumplido y quién no se ha verificado.',
      );
}
