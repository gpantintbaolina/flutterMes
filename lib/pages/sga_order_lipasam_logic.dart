/// Business logic helpers for [SgaOrderLipasamSap] extracted into a pure,
/// context-free class so they can be unit-tested without Flutter widgets.
class SgaOrderLipasamLogic {
  SgaOrderLipasamLogic._();

  /// Returns `true` when [sel]'s `quantity` is strictly greater than
  /// `cantidad_pendiente`. Accepts numeric strings or numbers.
  static bool exceedsPending(Map<String, dynamic> sel) {
    final qty = num.tryParse((sel['quantity'] ?? '0').toString()) ?? 0;
    final pending =
        num.tryParse((sel['cantidad_pendiente'] ?? '0').toString()) ?? 0;
    return qty > pending;
  }

  /// Returns `true` when at least one item in [items] exceeds its pending
  /// quantity and has not yet been reported (`reported_excess != true`).
  static bool hasUnreportedExcesses(List<Map<String, dynamic>> items) {
    return items
        .any((sel) => exceedsPending(sel) && sel['reported_excess'] != true);
  }

  /// Zero-pads and formats [d] as `yyyy-MM-dd`.
  static String formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Parses a warehouse/option list that may contain Maps or plain values into
  /// a deduplicated list of `{value, label}` maps.
  static List<Map<String, dynamic>> parseOptions(List<dynamic> opts) {
    final seen = <dynamic>{};
    final result = <Map<String, dynamic>>[];
    for (final o in opts) {
      dynamic val;
      String label;
      if (o is Map) {
        val = o['id'] ?? o['value'] ?? o['code'] ?? o;
        label = (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
            .toString();
      } else {
        val = o;
        label = o.toString();
      }
      if (seen.contains(val)) continue;
      seen.add(val);
      result.add({'value': val, 'label': label});
    }
    return result;
  }

  /// Converts [items] (selected reception lines) into the SAP positions payload,
  /// rounding floating-point quantities to the nearest integer.
  static List<Map<String, dynamic>> buildSapPositions(
      List<Map<String, dynamic>> items) {
    return items.map((e) {
      final num? parsed = num.tryParse(e['quantity'].toString());
      final int qty = parsed == null
          ? 0
          : (parsed is double ? parsed.round() : parsed.toInt());
      return {
        'posicion': e['n_position_order'],
        'cantidad': qty,
        'unidadMedida': e['unit_measure'],
        'codigoArticulo': e['codeSku'],
        'short_desc': e['short_desc'],
        'preis': e['preis'],
        'kntp': e['kntp'],
      };
    }).toList();
  }

  /// Normalises the raw SAP `posiciones.item` response to a typed list.
  /// Handles both a JSON array and a single JSON object.
  static List<Map<String, dynamic>> parsePedidosRaw(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (raw is Map) {
      return [Map<String, dynamic>.from(raw)];
    }
    return [];
  }

  /// Extracts the products payload sent to the backend after a successful
  /// albaran creation.
  static List<Map<String, dynamic>> buildProductsPayload(
      List<Map<String, dynamic>> positions, dynamic slotId) {
    return positions.map((e) {
      return {
        'code_sku': e['codigoArticulo'],
        'quantityValidated': e['cantidad'],
        'unit_measure': e['unidadMedida'],
        'short_desc': e['short_desc'],
        'unit_price': double.tryParse(e['preis']?.toString() ?? '0') ?? 0.0,
        'cost_center': e['kntp'],
        'slot_id': slotId,
      };
    }).toList();
  }
}
