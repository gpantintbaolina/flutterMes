/// Lógica pura extraída de [SgaLocationUnifiedForm] para permitir tests
/// unitarios sin contexto ni widgets.
///
/// Cubre las dos modalidades de la pantalla:
/// - **Interno**: traslado de stock dentro del mismo almacén.
/// - **Cross Docking**: traslado entre almacenes distintos con generación de QR.
class SgaLocationUnifiedLogic {
  SgaLocationUnifiedLogic._();

  /// `true` cuando se cumplen todos los requisitos para enviar un cross docking:
  /// ambos almacenes seleccionados, al menos un artículo, destino ≠ origen y
  /// QR confirmado por el usuario. [selectedKitsCount] cuenta los lotes de
  /// kit elegidos: un traslado puede llevar solo kits.
  static bool canSubmitCross({
    required dynamic selectedWarehouse,
    required dynamic selectedDestWarehouse,
    required Map<int, int> selectedQuantities,
    required bool qrConfirmed,
    int selectedKitsCount = 0,
  }) {
    return selectedDestWarehouse != null &&
        selectedWarehouse != null &&
        (selectedQuantities.isNotEmpty || selectedKitsCount > 0) &&
        selectedDestWarehouse != selectedWarehouse &&
        qrConfirmed;
  }

  /// Determina si el usuario puede avanzar al siguiente paso del `Stepper`.
  ///
  /// - Paso 0: almacén seleccionado.
  /// - Paso 1: al menos un artículo (o lote de kit) con cantidad > 0.
  /// - Paso 2 cross: [canSubmitCrossValue] debe ser `true`.
  /// - Paso 2 interno: siempre `false` (el guardado es por artículo).
  static bool canStepContinue({
    required int currentStep,
    required dynamic selectedWarehouse,
    required Map<int, int> selectedQuantities,
    required String tipo,
    required bool canSubmitCrossValue,
    int selectedKitsCount = 0,
  }) {
    if (currentStep == 0) return selectedWarehouse != null;
    if (currentStep == 1) {
      return selectedQuantities.isNotEmpty || selectedKitsCount > 0;
    }
    if (currentStep == 2) {
      return tipo == 'cross' ? canSubmitCrossValue : false;
    }
    return false;
  }

  /// Formatea un [DateTime] como `'yyyy-MM-dd HH:mm'` con cero-relleno.
  static String formatDateTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}'
        ' ${two(dt.hour)}:${two(dt.minute)}';
  }

  /// Devuelve [input] recortado a [stockQty] cuando lo supera.
  static int clampQuantity(int input, int stockQty) =>
      input > stockQty ? stockQty : input;

  /// `true` cuando la cantidad seleccionada supera el stock disponible.
  static bool exceedsStock(int qty, int stockQty) => qty > stockQty;

  /// Filtra [slots] según [query] comparando contra `code` y `denominacion`.
  /// Devuelve la lista completa cuando [query] está vacío.
  static List<dynamic> filterSlots(List<dynamic> slots, String query) {
    if (query.isEmpty) return slots;
    final lower = query.toLowerCase();
    return slots.where((s) {
      final code = (s as Map)['code']?.toString().toLowerCase() ?? '';
      final den = s['denominacion']?.toString().toLowerCase() ?? '';
      return code.contains(lower) || den.contains(lower);
    }).toList();
  }

  /// Parsea la lista de almacenes a `{value, label}`, deduplicando por `id`
  /// y excluyendo los ids presentes en [excluded].
  static List<Map<String, dynamic>> parseWarehouseOptions(
    List<dynamic> warehouses, {
    Set<dynamic> excluded = const {},
  }) {
    final seen = <dynamic>{};
    final result = <Map<String, dynamic>>[];
    for (final o in warehouses) {
      final val = o is Map ? (o['id'] ?? o['value'] ?? o) : o;
      if (excluded.contains(val)) continue;
      final label = o is Map
          ? (o['name'] ?? o['label'] ?? o['description'] ?? o).toString()
          : o.toString();
      if (seen.contains(val)) continue;
      seen.add(val);
      result.add({'value': val, 'label': label});
    }
    return result;
  }

  /// Devuelve los stocks cuyo `id` está en [selectedQuantities].
  static List<dynamic> getSelectedStocks(
    List<dynamic> stocks,
    Map<int, int> selectedQuantities,
  ) =>
      stocks.where((s) => selectedQuantities.containsKey(s['id'] as int)).toList();

  /// Construye el listado de artículos para el PDF de cross docking.
  static List<Map<String, dynamic>> buildPrintArticles(
    List<dynamic> stocks,
    Map<int, int> selectedQuantities,
  ) {
    return stocks
        .where((s) => selectedQuantities.containsKey(s['id'] as int))
        .map((s) {
      final article = s['article'] as Map?;
      return {
        'code': article?['sku_code']?.toString() ?? '',
        'desc': article?['short_desc']?.toString() ?? '',
        'qty': selectedQuantities[s['id'] as int] ?? 0,
      };
    }).toList();
  }
}
