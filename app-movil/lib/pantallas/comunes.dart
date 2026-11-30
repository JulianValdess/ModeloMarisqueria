import 'package:flutter/material.dart';

import '../api/cliente_api.dart';

/// Cuando algo no carga: mensaje claro y boton para intentar de nuevo.
class VistaError extends StatelessWidget {
  const VistaError({super.key, required this.error, required this.alReintentar});

  final Object error;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final sinConexion = error is ErrorApi && (error as ErrorApi).tipo == TipoErrorApi.sinConexion;
    final mensaje = error is ErrorApi ? (error as ErrorApi).mensaje : 'Algo salió mal. Intente de nuevo.';
    return ListView(
      // ListView (y no Column) para que el "jalar para actualizar" funcione tambien aqui.
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 48),
        Icon(sinConexion ? Icons.wifi_off : Icons.error_outline, size: 56, color: colores.error),
        const SizedBox(height: 16),
        Text(mensaje, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 24),
        Center(
          child: FilledButton.icon(
            onPressed: alReintentar,
            icon: const Icon(Icons.refresh),
            label: const Text('Intentar de nuevo'),
          ),
        ),
      ],
    );
  }
}

/// La imagen anotada (evidencia) de una verificacion, con su espera y su error.
class ImagenVerificacion extends StatelessWidget {
  const ImagenVerificacion({super.key, required this.url, this.altura});

  final Uri url;
  final double? altura;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        url.toString(),
        height: altura,
        fit: BoxFit.contain,
        semanticLabel: 'Foto de la verificación con las prendas marcadas',
        loadingBuilder: (_, hijo, progreso) => progreso == null
            ? hijo
            : SizedBox(height: altura ?? 240, child: const Center(child: CircularProgressIndicator())),
        errorBuilder: (_, _, _) => Container(
          height: altura ?? 160,
          color: colores.surfaceContainerHighest,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(16),
          child: const Text('No se pudo cargar la foto.', textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// Un renglon con etiqueta, barra de porcentaje y valor (version compacta de las graficas del panel).
class BarraPorcentaje extends StatelessWidget {
  const BarraPorcentaje({super.key, required this.etiqueta, required this.valor, this.detalle, this.color});

  final String etiqueta;

  /// 0 a 100; null = sin datos.
  final double? valor;
  final String? detalle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      label: '$etiqueta: ${valor == null ? 'sin datos' : '${valor!.round()} por ciento'}${detalle == null ? '' : ', $detalle'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(etiqueta, style: tema.textTheme.bodyMedium)),
                Text(valor == null ? '—' : '${valor!.round()} %', style: tema.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: (valor ?? 0) / 100,
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: color,
            ),
            if (detalle != null) ...[
              const SizedBox(height: 2),
              Text(detalle!, style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Titulo de una seccion dentro de una lista.
class TituloSeccion extends StatelessWidget {
  const TituloSeccion(this.texto, {super.key, this.contador});

  final String texto;
  final int? contador;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Row(
          children: [
            Expanded(child: Text(texto, style: Theme.of(context).textTheme.titleMedium)),
            if (contador != null) Badge.count(count: contador!, isLabelVisible: contador! > 0),
          ],
        ),
      );
}
