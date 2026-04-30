/// Lógica pura extraída de [SgaArticleTransfersList].
class SgaArticleTransfersListLogic {
  SgaArticleTransfersListLogic._();

  /// Transforma un elemento crudo de la API en el mapa de columnas que
  /// muestra `MesDataTablePage`.
  static Map<String, dynamic> formatElement(Map<String, dynamic>? element) {
    return {
      'gp_id': element?['id'] ?? '',
      'ID transferencia': element?['group_uuid'] ?? '',
      'Artículo': element?['article']?['short_desc'] ?? '',
      'Usuario que envió': element?['responsible']?['fullName'] ?? '',
      'Cantidad enviada': element?['quantity'] ?? '',
      'Fecha de envío': element?['transfer_date'] ?? '',
      'Estado': 'En proceso',
    };
  }

  /// Devuelve el ID de transferencia del elemento ya formateado.
  /// Cadena vacía cuando no existe.
  static String getTransferId(Map<String, dynamic>? element) =>
      (element?['ID transferencia'] ?? '').toString();
}
