/// Lógica pura de la pantalla de picking (`sga_picking.dart`), separada para
/// poder probarla sin widgets.
class SgaPickingLogic {
  /// Datos informativos de la orden de trabajo SAP y del centro de coste de una
  /// orden interna, como pares (etiqueta, valor) listos para pintar. Solo se
  /// devuelven los que tienen valor; si la orden no tiene ninguno, la lista va
  /// vacía y la sección no se muestra.
  static List<(String, String)> workOrderRows(Map<String, dynamic> order) {
    String clean(dynamic v) => (v ?? '').toString().trim();
    String noZeros(String v) => v.replaceFirst(RegExp(r'^0+(?=.)'), '');

    final rows = <(String, String)>[];
    void add(String label, String value) {
      if (value.isNotEmpty) rows.add((label, value));
    }

    final sap = order['sap_orden'] is Map
        ? Map<String, dynamic>.from(order['sap_orden'] as Map)
        : <String, dynamic>{};
    final aufnr = clean(sap['aufnr']).isNotEmpty
        ? clean(sap['aufnr'])
        : clean(order['sap_orden_aufnr']);

    add('Orden de trabajo (AUFNR)', noZeros(aufnr));
    add('Descripción tarea (KTEXT)', clean(sap['ktext']));
    add('Tipo de orden (AUART)', clean(sap['auart']));
    final ilart = clean(sap['ilart']);
    final ilatx = clean(sap['ilatx']);
    add('Tipo de actividad (ILART)',
        [ilart, ilatx].where((s) => s.isNotEmpty).join(' · '));
    add('Equipo (EQUNR)', noZeros(clean(sap['equnr'])));
    add('Descripción equipo (EQKTX)',
        clean(sap['eqktx']).replaceAll(RegExp(r'\s+'), ' '));
    add('Fecha inicio (GSTRP)', formatDate(clean(sap['gstrp'])));
    add('Centro de coste', clean(order['cost_center']));
    return rows;
  }

  /// `2026-10-28` o `2026-10-28T00:00:00.000000Z` → `28/10/2026`. Si no se
  /// reconoce, se devuelve tal cual.
  static String formatDate(String raw) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (m == null) return raw;
    return '${m.group(3)}/${m.group(2)}/${m.group(1)}';
  }
}
