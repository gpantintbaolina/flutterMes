/// Lógica pura extraída de [SgaArticleTransfersList].
///
/// La lista pide al servidor una fila por traslado (`grouped=1`): cada elemento
/// agrupa todas las líneas que comparten `group_uuid`.
class SgaArticleTransfersListLogic {
  SgaArticleTransfersListLogic._();

  /// Parámetro que hace que la API devuelva los traslados agrupados.
  static const String groupedFilter = '&grouped=1';

  /// Máximo de artículos que se nombran en la fila antes de resumir con "+N".
  static const int maxNamesInRow = 3;

  /// Transforma un traslado agrupado de la API en el mapa de columnas que
  /// muestra `MesDataTablePage`.
  static Map<String, dynamic> formatElement(Map<String, dynamic>? element) {
    return {
      'gp_id': element?['id'] ?? '',
      'ID transferencia': element?['group_uuid'] ?? '',
      'Artículos': articlesSummary(element),
      'Líneas': element?['lines_count'] ?? '',
      'Cantidad enviada': element?['total_quantity'] ?? '',
      'Origen': element?['warehouse_from']?['name'] ?? '',
      'Destino': element?['warehouse_to']?['name'] ?? '',
      'Usuario que envió': element?['responsible']?['user'] ??
          element?['responsible']?['fullName'] ??
          '',
      'Fecha de envío': element?['transfer_date'] ?? '',
      'Estado': 'En proceso',
    };
  }

  /// Nombres de los artículos del traslado: los primeros [maxNamesInRow] y
  /// "+N" con el resto.
  static String articlesSummary(Map<String, dynamic>? element) {
    final names = ((element?['articles'] as List?) ?? const [])
        .map((e) => (e ?? '').toString())
        .where((e) => e.isNotEmpty)
        .toList();
    if (names.length <= maxNamesInRow) return names.join(', ');
    final rest = names.length - maxNamesInRow;
    return '${names.take(maxNamesInRow).join(', ')} +$rest';
  }

  /// Líneas del traslado (`{name, quantity}`) del elemento crudo de la API.
  static List<Map<String, dynamic>> lines(Map<String, dynamic>? element) =>
      ((element?['lines'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  /// Devuelve el ID de transferencia del elemento ya formateado.
  /// Cadena vacía cuando no existe.
  static String getTransferId(Map<String, dynamic>? element) =>
      (element?['ID transferencia'] ?? '').toString();
}
