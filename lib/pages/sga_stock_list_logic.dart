/// Lógica pura extraída de [SgaStockList].
class SgaStockListLogic {
  SgaStockListLogic._();

  /// Transforma un elemento crudo de la API en el mapa de columnas que
  /// muestra `MesDataTablePage`.
  static Map<String, dynamic> formatElement(Map<String, dynamic>? element) {
    return {
      'gp_id': element?['id'] ?? '',
      'Almacén': element?['slot']?['warehouse']?['name'] ?? '—',
      'SKU': element?['article']?['sku_code'] ?? '—',
      'Artículo': element?['article']?['short_desc'] ?? '—',
      'Cantidad': element?['quantity'] ?? '',
      'Slot': element?['slot']?['code'] ?? '—',
      'Denominación': element?['slot']?['denominacion'] ?? '—',
      'Dependencia': element?['slot']?['dependency']?['name'] ?? '—',
      '#all': element,
    };
  }
}
