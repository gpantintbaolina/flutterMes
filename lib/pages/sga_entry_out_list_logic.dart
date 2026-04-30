/// Lógica pura extraída de [SgaEntryOutList].
class SgaEntryOutListLogic {
  SgaEntryOutListLogic._();

  /// Transforma un elemento crudo de la API en el mapa de columnas que
  /// muestra `MesDataTablePage`.
  static Map<String, dynamic> formatElement(Map<String, dynamic>? element) {
    return {
      'gp_id': element?['id'] ?? '',
      'Almacén': element?['warehouse']?['name'] ?? '',
      'Artículo': element?['article']?['short_desc'] ?? '',
      'Cantidad stock del artículo': element?['amount'] ?? '',
      'Tipo de Movimiento': element?['movement_type']?['description'] ?? '',
    };
  }
}
