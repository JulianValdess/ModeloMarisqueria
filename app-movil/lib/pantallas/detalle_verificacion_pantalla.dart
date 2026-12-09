import 'package:flutter/material.dart';

import '../api/cliente_api.dart';
import '../formato.dart';
import '../modelos/historial.dart';
import 'comunes.dart';

/// Una verificacion: la imagen anotada en grande (se puede acercar) y como salio cada prenda.
class DetalleVerificacionPantalla extends StatelessWidget {
  const DetalleVerificacionPantalla({super.key, required this.verificacion, required this.api, this.registro});

  final Verificacion verificacion;
  final ClienteApi api;

  /// De quien es, cuando se abre desde Registros. En Mi historial no hace falta.
  final Registro? registro;

  @override
  Widget build(BuildContext context) {
    final v = verificacion;
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(fechaCorta(v.fechaHora))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (registro case final r?)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r.nombre, style: tema.textTheme.titleLarge),
              subtitle: Text('${r.numeroEmpleado} · ${r.area}'),
            ),
          Card(
            color: v.cumple ? tema.colorScheme.secondaryContainer : tema.colorScheme.tertiaryContainer,
            child: ListTile(
              leading: Icon(v.cumple ? Icons.check_circle : Icons.info, size: 32),
              title: Text(v.cumple ? 'Equipo completo' : 'Faltó: ${unirConY(v.faltaron)}',
                  style: tema.textTheme.titleMedium),
            ),
          ),
          const SizedBox(height: 12),
          // Se puede acercar con dos dedos para ver las cajas.
          InteractiveViewer(maxScale: 4, child: ImagenVerificacion(url: api.urlImagen(v.imagenUrl))),
          const SizedBox(height: 4),
          Text('Puede acercar la foto con dos dedos.', textAlign: TextAlign.center, style: tema.textTheme.bodySmall),
          const SizedBox(height: 12),
          for (final p in v.prendas)
            ListTile(
              dense: true,
              leading: Icon(p.detectada ? Icons.check : Icons.close),
              title: Text(p.clase),
              subtitle: Text(p.obligatoria ? 'Su área la exige' : 'Su área no la exige'),
              trailing: Text(p.confianza == null ? '' : '${(p.confianza! * 100).round()} %'),
            ),
          const SizedBox(height: 8),
          Text(
            'Verificado en: ${v.dispositivo}\n'
            'Modelo ${v.versionModelo} · umbral ${(v.umbral * 100).round()} % · folio ${v.id}',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
