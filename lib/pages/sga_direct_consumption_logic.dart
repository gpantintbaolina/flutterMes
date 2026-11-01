import 'dart:convert';

/// Tipo de imputación del consumo inmediato. Son excluyentes: el servidor
/// devuelve 422 si llegan las dos.
enum SgaImputationType { order, costCenter }

/// Línea de consumo inmediato montada en cliente.
///
/// Para artículos, [itemId] es el `article_id`; para kits, el `kit_id`.
/// [lotCostCenter] solo aplica a kits: identifica el lote dentro del slot
/// (`''` = lote sin centro de coste).
class SgaConsumptionLine {
  final bool isKit;
  final int itemId;
  final String itemName;
  final String itemCode;
  final int slotId;
  final String slotCode;
  final String lotCostCenter;
  final num available;

  /// `min_stock` del artículo (null en kits o si no tiene).
  final num? minStock;
  num quantity;

  SgaConsumptionLine({
    required this.isKit,
    required this.itemId,
    required this.itemName,
    required this.itemCode,
    required this.slotId,
    required this.slotCode,
    required this.available,
    required this.quantity,
    this.lotCostCenter = '',
    this.minStock,
  });

  /// Clave que identifica de dónde sale el stock. Dos líneas con la misma
  /// clave se sumarían en servidor y podrían superar el stock del slot/lote.
  String get stockKey =>
      isKit ? 'kit:$itemId:$slotId:$lotCostCenter' : 'article:$itemId:$slotId';

  Map<String, dynamic> toJson() => {
        'line_type': isKit ? 'kit' : 'article',
        if (isKit) 'kit_id': itemId else 'article_id': itemId,
        if (isKit) 'cost_center': lotCostCenter,
        'slot_id': slotId,
        'quantity': quantity,
      };
}

/// Resultado del POST de consumo inmediato, ya clasificado.
class SgaConsumptionResult {
  final bool partial;
  final String orderCode;
  final String message;
  final List<Map<String, dynamic>> failedLines;

  const SgaConsumptionResult({
    required this.partial,
    required this.orderCode,
    required this.message,
    required this.failedLines,
  });
}

/// Permiso de consumo inmediato del usuario autenticado
/// (`GET sga/warehouses/users/my-permissions`).
class SgaConsumptionPermissions {
  final bool canConsume;

  /// Almacenes en los que puede consumir. Solo tiene sentido con
  /// [canConsume] a `true`.
  final Set<int> warehouseIds;

  const SgaConsumptionPermissions({
    required this.canConsume,
    required this.warehouseIds,
  });

  static const none =
      SgaConsumptionPermissions(canConsume: false, warehouseIds: {});

  /// El permiso sin almacenes no sirve de nada: no habría qué elegir.
  bool get isUsable => canConsume && warehouseIds.isNotEmpty;
}

/// Lógica pura de la pantalla de consumo inmediato (SGA), sin widgets ni
/// contexto para poder testearla.
class SgaDirectConsumptionLogic {
  SgaDirectConsumptionLogic._();

  /// Quita los ceros a la izquierda del SKU **solo para mostrarlo**. Nunca
  /// usar el resultado para enviar o comparar.
  static String displaySku(String? code) {
    if (code == null || code.isEmpty) return '';
    final trimmed = code.replaceFirst(RegExp(r'^0+'), '');
    return trimmed.isEmpty ? '0' : trimmed;
  }

  /// Busca en [items] (artículos o kits con stock) el que corresponde a un
  /// código escaneado. Acepta:
  /// - la etiqueta QR de SGA, `articleId|nPedido[|KOSTL]` (se busca por id y,
  ///   si no, por SKU: el backend usa el SKU cuando la línea no tiene id);
  /// - un JSON con `id`/`article_id`/`kit_id` o `sku_code`/`code`;
  /// - el SKU suelto, con o sin los ceros a la izquierda.
  /// Devuelve null si no casa con ninguno.
  static Map? matchScannedItem(List items, String scanned) {
    final raw = scanned.trim();
    if (raw.isEmpty) return null;

    final ids = <String>[];
    final skus = <String>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        for (final k in ['id', 'article_id', 'kit_id']) {
          if (decoded[k] != null) ids.add(decoded[k].toString());
        }
        for (final k in ['sku_code', 'code']) {
          if (decoded[k] != null) skus.add(decoded[k].toString());
        }
      }
    } catch (_) {}
    if (ids.isEmpty && skus.isEmpty) {
      if (raw.contains('|')) {
        final first = raw.split('|').first.trim();
        ids.add(first);
        skus.add(first);
      } else {
        skus.add(raw);
      }
    }

    final maps = items.whereType<Map>();
    for (final id in ids) {
      for (final item in maps) {
        if (item['id']?.toString() == id) return item;
      }
    }
    for (final sku in skus) {
      final wanted = displaySku(sku.trim()).toLowerCase();
      if (wanted.isEmpty) continue;
      for (final item in maps) {
        final code = displaySku(item['sku_code']?.toString()).toLowerCase();
        if (code == wanted) return item;
      }
    }
    return null;
  }

  /// `KOSTL` llega rellenado con espacios desde SAP y el servidor espera el
  /// código exacto.
  static String cecoCode(Map ceco) => (ceco['KOSTL'] ?? '').toString().trim();

  static String cecoLabel(Map ceco) {
    final text = (ceco['KTEXT'] ?? ceco['LTEXT'] ?? '').toString().trim();
    final code = cecoCode(ceco);
    return text.isEmpty ? code : '$code — $text';
  }

  static List<dynamic> filterCecos(List<dynamic> cecos, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return cecos;
    return cecos.where((c) {
      final m = c as Map;
      return cecoCode(m).toLowerCase().contains(q) ||
          (m['KTEXT'] ?? '').toString().toLowerCase().contains(q) ||
          (m['LTEXT'] ?? '').toString().toLowerCase().contains(q);
    }).toList();
  }

  /// Todos los datos informativos de una orden de trabajo SAP, para la tarjeta
  /// del paso "Imputación". Vacíos fuera; la tarjeta ya oculta los vacíos.
  static List<MapEntry<String, String>> orderDetails(Map order) {
    String s(String k) =>
        (order[k] ?? '').toString().trim().replaceAll(RegExp(r'\s+'), ' ');
    final ilart = s('ilart');
    final ilatx = s('ilatx');
    return [
      MapEntry('Tipo de orden (AUART)', s('auart')),
      MapEntry('Tipo de actividad (ILART)',
          [ilart, ilatx].where((v) => v.isNotEmpty).join(' · ')),
      MapEntry(
          'Equipo (EQUNR)', s('equnr').replaceFirst(RegExp(r'^0+(?=.)'), '')),
      MapEntry('Descripción equipo (EQKTX)', s('eqktx')),
      MapEntry('Fecha inicio (GSTRP)', formatSapDate(s('gstrp'))),
    ].where((e) => e.value.isNotEmpty).toList();
  }

  /// Todos los datos informativos de un centro de coste SAP. La descripción
  /// larga solo si aporta algo respecto a la corta, y la validez solo si tiene
  /// fecha fin real (SAP usa 9999-12-31 para "sin fin").
  static List<MapEntry<String, String>> cecoDetails(Map ceco) {
    String s(String k) => (ceco[k] ?? '').toString().trim();
    final ktext = s('KTEXT');
    final ltext = s('LTEXT');
    final datbi = s('DATBI');
    return [
      if (ltext.isNotEmpty && ltext != ktext)
        MapEntry('Descripción larga (LTEXT)', ltext),
      MapEntry('Área de controlling (KOKRS)', s('KOKRS')),
      if (datbi.isNotEmpty && !datbi.startsWith('9999'))
        MapEntry('Válido hasta (DATBI)', formatSapDate(datbi)),
    ].where((e) => e.value.isNotEmpty).toList();
  }

  /// `2026-10-28`, `2026-10-28T00:00:00Z` o `20261028` → `28/10/2026`. Si no se
  /// reconoce, se devuelve tal cual.
  static String formatSapDate(String raw) {
    final m = RegExp(r'^(\d{4})-?(\d{2})-?(\d{2})').firstMatch(raw.trim());
    if (m == null) return raw;
    return '${m.group(3)}/${m.group(2)}/${m.group(1)}';
  }

  static String orderLabel(Map order) {
    final aufnr = (order['aufnr'] ?? '').toString();
    final ktext = (order['ktext'] ?? '').toString().trim();
    return ktext.isEmpty ? aufnr : '$aufnr — $ktext';
  }

  /// `true` si ya hay una línea que toma stock del mismo slot/lote.
  static bool isDuplicate(
          List<SgaConsumptionLine> lines, SgaConsumptionLine candidate) =>
      lines.any((l) => l.stockKey == candidate.stockKey);

  static bool isValidQuantity(num quantity, num available) =>
      quantity > 0.001 && quantity <= available;

  /// Condiciones para poder enviar: almacén, exactamente una imputación y al
  /// menos una línea con cantidad válida.
  static bool canSubmit({
    required dynamic warehouseId,
    required String? sapOrderAufnr,
    required String? costCenter,
    required List<SgaConsumptionLine> lines,
  }) {
    final hasOrder = (sapOrderAufnr ?? '').trim().isNotEmpty;
    final hasCeco = (costCenter ?? '').trim().isNotEmpty;
    return warehouseId != null &&
        (hasOrder != hasCeco) &&
        lines.isNotEmpty &&
        lines.every((l) => isValidQuantity(l.quantity, l.available));
  }

  static Map<String, dynamic> buildPayload({
    required dynamic warehouseId,
    required SgaImputationType imputationType,
    required String? sapOrderAufnr,
    required String? costCenter,
    required String observations,
    required List<SgaConsumptionLine> lines,
  }) {
    return {
      'warehouse_from_id': warehouseId,
      if (observations.trim().isNotEmpty) 'observations': observations.trim(),
      if (imputationType == SgaImputationType.order)
        'sap_orden_aufnr': (sapOrderAufnr ?? '').trim()
      else
        'cost_center': (costCenter ?? '').trim(),
      'lines': lines.map((l) => l.toJson()).toList(),
    };
  }

  /// Clasifica una respuesta 200. `success: true` con `partial: true` no es
  /// un éxito completo: se devuelve [SgaConsumptionResult.partial] a `true`.
  static SgaConsumptionResult parseSuccess(dynamic body) {
    final map = body is Map ? body : const {};
    final order = map['order'] is Map ? map['order'] as Map : const {};
    return SgaConsumptionResult(
      partial: map['partial'] == true,
      orderCode: (order['code'] ?? '').toString(),
      message: (map['data'] ?? '').toString(),
      failedLines: parseFailedLines(map['failed_lines']),
    );
  }

  static List<Map<String, dynamic>> parseFailedLines(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// `errors` es un string en errores de negocio y un mapa
  /// `{campo: [mensajes]}` en errores de validación.
  static String parseErrors(dynamic errors) {
    if (errors == null) return 'Error desconocido';
    if (errors is String) return errors;
    if (errors is Map) {
      if (errors['description'] != null) {
        return errors['description'].toString();
      }
      final msgs = <String>[];
      for (final v in errors.values) {
        if (v is List) {
          msgs.addAll(v.map((e) => e.toString()));
        } else if (v != null) {
          msgs.add(v.toString());
        }
      }
      return msgs.isEmpty ? 'Error desconocido' : msgs.join('\n');
    }
    if (errors is List) return errors.map((e) => e.toString()).join('\n');
    return errors.toString();
  }

  /// Decodifica el cuerpo de un error. El interceptor de Dio sustituye el
  /// mensaje de los 5xx por uno genérico, pero la respuesta original sigue
  /// en bytes: así se recupera p.ej. «No hay stock suficiente en el slot».
  static Map<String, dynamic>? decodeErrorBody(dynamic data) {
    try {
      final String text;
      if (data is List<int>) {
        text = utf8.decode(data);
      } else if (data is String) {
        text = data;
      } else if (data is Map) {
        return Map<String, dynamic>.from(data);
      } else {
        return null;
      }
      final decoded = jsonDecode(text);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  /// Lee la respuesta de `my-permissions`. Ante cualquier forma inesperada
  /// devuelve [SgaConsumptionPermissions.none]: la opción no se muestra.
  static SgaConsumptionPermissions parsePermissions(dynamic res) {
    final data = res is Map ? res['data'] : null;
    if (data is! Map || data['direct_consumption'] != true) {
      return SgaConsumptionPermissions.none;
    }
    final raw = data['direct_consumption_warehouse_ids'];
    final ids = raw is List
        ? raw.map((e) => int.tryParse(e.toString())).whereType<int>().toSet()
        : <int>{};
    return SgaConsumptionPermissions(canConsume: true, warehouseIds: ids);
  }

  /// Deja solo los almacenes en los que el usuario puede consumir.
  static List<dynamic> filterAllowedWarehouses(
      List<dynamic> warehouses, Set<int> allowedIds) {
    return warehouses.where((w) {
      final id = w is Map ? int.tryParse(w['id'].toString()) : null;
      return id != null && allowedIds.contains(id);
    }).toList();
  }

  /// Extrae la lista `data` de un sobre `{success, data}`.
  static List<dynamic> dataList(dynamic res) {
    if (res is Map && res['data'] is List) return res['data'] as List;
    if (res is List) return res;
    return [];
  }
}
