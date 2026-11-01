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

  /// Returns `true` when an order line has nothing left to receive
  /// (`MENGE_PDTE` <= 0). An empty or unparseable value returns `false`: "SAP
  /// does not report it" must not look like "nothing left". Accepts a decimal
  /// comma ("0,000").
  static bool hasNoPending(dynamic mengePdte) {
    final raw = (mengePdte ?? '').toString().trim().replaceAll(',', '.');
    if (raw.isEmpty) return false;
    final value = num.tryParse(raw);
    return value != null && value <= 0;
  }

  /// Identifies an order line by order number + position. Searching by
  /// provider, SAP returns lines from many orders and the position alone
  /// (00010, 00020…) repeats in all of them.
  static String lineKey(Map<String, dynamic> item) =>
      '${item['EBELN'] ?? ''}-${item['BNFPO'] ?? ''}';

  /// Order number for the albarán: the one of the validated lines (an albarán
  /// in SAP belongs to a single order). Falls back to [typedOrder].
  static String albaranOrder(
      List<Map<String, dynamic>> selected, String typedOrder) {
    for (final s in selected) {
      final p = (s['n_pedido'] ?? '').toString();
      if (p.isNotEmpty) return p;
    }
    return typedOrder;
  }

  /// Order number of an already validated line that belongs to a different
  /// order than [item], or `null` if there is none.
  static String? otherSelectedOrder(
      List<Map<String, dynamic>> selected, Map<String, dynamic> item) {
    final pedido = (item['EBELN'] ?? '').toString();
    if (pedido.isEmpty) return null;
    for (final s in selected) {
      final p = (s['n_pedido'] ?? '').toString();
      if (p.isNotEmpty && p != pedido) return p;
    }
    return null;
  }

  /// Lines matching [query] by SKU (`MATNR`, with or without leading zeros)
  /// or by name (`TXZ01`), case-insensitive. An empty query returns [items].
  static List<Map<String, dynamic>> searchLines(
      List<Map<String, dynamic>> items, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((item) {
      final matnr = (item['MATNR'] ?? '').toString().toLowerCase();
      final sku = matnr.replaceFirst(RegExp(r'^0+(?=.)'), '');
      final name = (item['TXZ01'] ?? '').toString().toLowerCase();
      return matnr.contains(q) || sku.contains(q) || name.contains(q);
    }).toList();
  }

  /// Order lines to show in step 2. With [hideNoPending] the lines with
  /// nothing left to receive (`MENGE_PDTE` <= 0) are left out.
  static List<Map<String, dynamic>> visibleLines(
      List<Map<String, dynamic>> items, bool hideNoPending) {
    if (!hideNoPending) return items;
    return items.where((item) => !hasNoPending(item['MENGE_PDTE'])).toList();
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
        // Centro de coste SAP (KOSTL): se guarda en la línea de recepción y sale
        // en la etiqueta QR. Antes la app no lo enviaba y la etiqueta salía sin él.
        'kostl': e['kostl'],
        // Equipo (EQUNR), su descripción (EQKTX, aún no la manda SAP) y orden
        // (AUFNR): también se guardan en la línea y salen en la etiqueta QR.
        'equnr': e['equnr'],
        'eqktx': e['eqktx'],
        'aufnr': e['aufnr'],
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

  /// Normaliza una fecha de SAP a `yyyy-MM-dd` para poder compararla como
  /// string. Acepta `yyyy-MM-dd`, `yyyyMMdd` y `dd.MM.yyyy`; devuelve `''`
  /// si no la reconoce. Igual que `normalizeSapDate` en la web.
  static String normalizeSapDate(dynamic value) {
    final s = (value ?? '').toString().trim();
    var m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(s);
    if (m != null) return '${m[1]}-${m[2]}-${m[3]}';
    m = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(s);
    if (m != null) return '${m[1]}-${m[2]}-${m[3]}';
    m = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(s);
    if (m != null) return '${m[3]}-${m[2]}-${m[1]}';
    return '';
  }

  /// SAP ignora desde/hasta en `consultar_pedidos`, así que el rango se
  /// aplica aquí sobre la fecha de entrega (`LFDAT`), igual que la web
  /// (`filterByLfdat`). [desde] y [hasta] van en `yyyy-MM-dd`; vacíos no
  /// filtran. Las posiciones sin `LFDAT` reconocible se mantienen para no
  /// ocultar líneas del pedido.
  static List<Map<String, dynamic>> filterByLfdat(
      List<Map<String, dynamic>> posiciones, String desde, String hasta) {
    final from = desde.trim();
    final to = hasta.trim();
    return posiciones.where((p) {
      final fecha = normalizeSapDate(p['LFDAT'] ?? p['lfdat']);
      if (fecha.isEmpty) return true;
      if (from.isNotEmpty && fecha.compareTo(from) < 0) return false;
      if (to.isNotEmpty && fecha.compareTo(to) > 0) return false;
      return true;
    }).toList();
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
