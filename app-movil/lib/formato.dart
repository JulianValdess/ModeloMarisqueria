// Fechas y textos en espanol, sin paquetes extra.

const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const _dias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

String hora(DateTime f) => '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';

bool mismoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "Hoy, 16:33", "Ayer, 09:10" o "lunes 24 nov, 07:49".
String fechaCorta(DateTime f, {DateTime? ahora}) {
  final hoy = ahora ?? DateTime.now();
  if (mismoDia(f, hoy)) return 'Hoy, ${hora(f)}';
  if (mismoDia(f, hoy.subtract(const Duration(days: 1)))) return 'Ayer, ${hora(f)}';
  return '${_dias[f.weekday - 1]} ${f.day} ${_meses[f.month - 1]}, ${hora(f)}';
}

/// "gorra", "gorra y cubrebocas", "gorra, cubrebocas y mandil".
String unirConY(List<String> partes) {
  if (partes.length <= 1) return partes.join();
  return '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
}

String porcentaje(double? valor) => valor == null ? '—' : '${valor.round()} %';
