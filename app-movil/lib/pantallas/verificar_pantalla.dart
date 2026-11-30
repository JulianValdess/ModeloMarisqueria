import 'package:flutter/material.dart';

import 'seccion_pendiente.dart';

/// Verificar en piso con el celular. Pendiente: camara, rafaga y POST /api/verificaciones.
class VerificarPantalla extends StatelessWidget {
  const VerificarPantalla({super.key});

  @override
  Widget build(BuildContext context) => const SeccionPendiente(
        icono: Icons.photo_camera,
        texto: 'Aquí podrá verificar el equipo de alguien con la cámara del teléfono, fuera de la estación.',
      );
}
