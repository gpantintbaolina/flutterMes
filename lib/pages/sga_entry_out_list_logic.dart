/// Lógica pura extraída de [SgaEntryOutList].
class SgaEntryOutListLogic {
  SgaEntryOutListLogic._();

  /// Transforma un elemento crudo de la API en el mapa de columnas que
  /// muestra `MesDataTablePage`.
  static Map<String, dynamic> formatElement(Map<String, dynamic>? element) {
    // Salidas por orden de consumo: a qué orden de trabajo SAP, equipo y centro de
    // coste fue el material. El resto de movimientos no tiene orden asociada.
    final order = element?['internal_order'];
    final sap = order is Map ? order['sap_orden'] : null;

    return {
      'gp_id': element?['id'] ?? '',
      'Almacén': element?['warehouse']?['name'] ?? '',
      'Artículo': element?['article']?['short_desc'] ?? '',
      'Cantidad stock del artículo': element?['amount'] ?? '',
      'Tipo de Movimiento': element?['movement_type']?['description'] ?? '',
      'Orden de trabajo SAP': order is Map
          ? _join(order['sap_orden_aufnr'], sap is Map ? sap['ktext'] : null)
          : '',
      'Equipo': sap is Map ? _join(sap['equnr'], sap['eqktx']) : '',
      'Centro de coste': order is Map ? (order['cost_center'] ?? '').toString() : '',
    };
  }

  /// "501212141 · Descripción": código sin ceros de SAP y descripción, si hay.
  static String _join(dynamic code, dynamic desc) {
    final c = (code ?? '').toString().trim();
    if (c.isEmpty) return '';
    final stripped = c.replaceFirst(RegExp(r'^0+(?=.)'), '');
    final d = (desc ?? '').toString().trim();
    return d.isEmpty ? stripped : '$stripped · $d';
  }
}
