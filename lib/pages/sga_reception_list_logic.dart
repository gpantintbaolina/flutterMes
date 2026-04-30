/// Lógica pura extraída de [SgaReceptionList] para permitir tests unitarios
/// sin contexto ni widgets.
class SgaReceptionListLogic {
  SgaReceptionListLogic._();

  static const Map<String, String> statusLabels = {
    'pending': 'Pendiente',
    'partial': 'Parcial',
    'processed': 'Procesado',
  };

  /// Traduce el código de estado de la API a su etiqueta en español.
  /// Devuelve cadena vacía si el estado no está mapeado.
  static String formatStatus(String? status) => statusLabels[status] ?? '';

  /// Devuelve `'Sí'` si `imagesReport` es diferente de la cadena `"[]"`,
  /// `'No'` en caso contrario.
  static String hasPackagingDamage(dynamic imagesReport) =>
      imagesReport == '[]' ? 'No' : 'Sí';

  /// Convierte la lista de líneas de albarán en un texto legible.
  /// Devuelve `'Sin artículos'` cuando [lines] es null.
  static String formatLines(dynamic lines) {
    if (lines == null) return 'Sin artículos';
    return (lines as List)
        .map((line) =>
            '- ${line['short_desc']} (Cantidad: ${line['quantity_validated']})')
        .join('\n');
  }

  /// Transforma un elemento crudo de la API en el mapa de columnas que
  /// muestra `MesDataTablePage`.
  static Map<String, dynamic> formatElement(Map<String, dynamic> element) {
    return {
      'gp_id': element['id'] ?? '',
      'Albaran': element['id_albaran'],
      'Estado': formatStatus(element['status']?.toString()),
      'Daños de empaque': hasPackagingDamage(element['images_report']),
      'Artículos': element['lines'] != null
          ? formatLines(element['lines'])
          : 'Sin artículos',
    };
  }
}
