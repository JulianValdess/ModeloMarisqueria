import 'package:flutter/material.dart';

/// Marcador de una seccion que todavia no se construye.
class SeccionPendiente extends StatelessWidget {
  const SeccionPendiente({super.key, required this.icono, required this.texto, this.arriba});

  final IconData icono;
  final String texto;

  /// Algo que ya se puede mostrar arriba del marcador (opcional).
  final Widget? arriba;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ?arriba,
        const SizedBox(height: 24),
        Icon(icono, size: 56, color: tema.colorScheme.outline),
        const SizedBox(height: 12),
        Text('En construcción', textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(texto, textAlign: TextAlign.center, style: TextStyle(color: tema.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
