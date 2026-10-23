/// Lógica pura extraída de las pantallas de distribución de recepciones
/// ([SgaReceptionDistributionList] / [SgaReceptionDistributionDetail]) para
/// permitir tests unitarios sin contexto ni widgets.
///
/// Contexto (SPEC-057): tras crear un albarán, cada línea entra a una zona
/// de recepción común (slot sin centro de coste). Esta pantalla permite
/// repartir esa cantidad hacia slot(s) finales asociados a un centro de
/// coste, en una o varias llamadas parciales, hasta agotar
/// `pending_to_distribute`.
class SgaReceptionDistributionLogic {
  SgaReceptionDistributionLogic._();

  /// Normaliza la respuesta de `GET lines/pending-distribution`, que puede
  /// venir como lista plana o envuelta en `{"data": [...]}`.
  static List<Map<String, dynamic>> parseLines(dynamic raw) {
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (raw is Map && raw['data'] is List) {
      return (raw['data'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  /// Cantidad pendiente de distribuir. Usa el accessor del backend si viene
  /// informado; si no, lo recalcula como `quantity_validated -
  /// distributed_quantity - returned_quantity - crossdocked_quantity`
  /// (nunca negativo). `crossdocked_quantity` es lo enviado a otro almacén
  /// por cross docking (SPEC-078, punto B).
  static num pendingToDistribute(Map<String, dynamic> line) {
    final rawPending = line['pending_to_distribute'];
    if (rawPending != null) {
      final parsed = num.tryParse(rawPending.toString());
      if (parsed != null) return parsed < 0 ? 0 : parsed;
    }
    final total =
        num.tryParse((line['quantity_validated'] ?? '0').toString()) ?? 0;
    final distributed =
        num.tryParse((line['distributed_quantity'] ?? '0').toString()) ?? 0;
    final returned =
        num.tryParse((line['returned_quantity'] ?? '0').toString()) ?? 0;
    final crossdocked =
        num.tryParse((line['crossdocked_quantity'] ?? '0').toString()) ?? 0;
    final remaining = total - distributed - returned - crossdocked;
    return remaining < 0 ? 0 : remaining;
  }

  static bool isFullyDistributed(Map<String, dynamic> line) =>
      pendingToDistribute(line) <= 0;

  /// Id del slot común actual de la línea (para excluirlo como destino).
  static dynamic currentSlotId(Map<String, dynamic> line) {
    final slot = line['slot'];
    return slot is Map ? slot['id'] : null;
  }

  /// Id del almacén de la recepción a la que pertenece la línea.
  static dynamic warehouseId(Map<String, dynamic> line) {
    final reception = line['reception'];
    if (reception is Map) {
      final warehouse = reception['warehouse'];
      if (warehouse is Map) return warehouse['id'];
    }
    return null;
  }

  static String costCenter(Map<String, dynamic> line) =>
      line['cost_center']?.toString().trim() ?? '';

  /// Extrae el slot de la respuesta de `GET lines/{line}/suggested-slot`
  /// (`{"data": {"slot": {...}, "reason": ..., "last_used_at": ...}}`).
  /// Devuelve `null` si no hay sugerencia (`data: null`) o el slot no trae
  /// `id`. El slot tiene el mismo formato que un item de `slots/list`.
  static Map<String, dynamic>? parseSuggestedSlot(dynamic res) {
    final data = res is Map ? res['data'] : null;
    final slot = data is Map ? data['slot'] : null;
    if (slot is! Map || slot['id'] == null) return null;
    return Map<String, dynamic>.from(slot);
  }

  /// Motivo de la sugerencia de `suggested-slot`: `'preferred_main'`,
  /// `'preferred'` o `'same_article'`. Cadena vacía si no hay sugerencia.
  static String parseSuggestedReason(dynamic res) {
    final data = res is Map ? res['data'] : null;
    return data is Map ? (data['reason']?.toString() ?? '') : '';
  }

  /// Normaliza una lista de ubicaciones preferentes (slot + `is_main`), ya
  /// ordenada por el backend (principal primero). Descarta items sin `id`.
  static List<Map<String, dynamic>> parsePreferredSlots(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .where((e) => e['id'] != null)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Ubicaciones preferentes de la respuesta de `suggested-slot`
  /// (`data.preferred_slots`).
  static List<Map<String, dynamic>> parseSuggestedPreferredSlots(dynamic res) {
    final data = res is Map ? res['data'] : null;
    return data is Map ? parsePreferredSlots(data['preferred_slots']) : [];
  }

  static bool isMainPreferred(Map slot) =>
      slot['is_main'] == true || slot['is_main'] == 1;

  /// Texto corto de las preferentes de una línea para la lista, p.ej.
  /// `★A-01-02 · B-03` (la principal con estrella). Vacío si no hay.
  static String preferredSlotsLabel(Map<String, dynamic> line) {
    return parsePreferredSlots(line['preferred_slots'])
        .map((s) =>
            '${isMainPreferred(s) ? '★' : ''}${s['code']?.toString() ?? ''}')
        .join(' · ');
  }

  /// Body para `POST lines/{line}/distribute` y `lines/{line}/return-to-provider`
  /// (mismo formato). `observations` se omite si viene vacío.
  static Map<String, dynamic> buildDistributePayload({
    required dynamic toSlotId,
    required num quantity,
    String? observations,
  }) {
    final payload = <String, dynamic>{
      'to_slot_id': toSlotId,
      'quantity': quantity,
    };
    final obs = observations?.trim() ?? '';
    if (obs.isNotEmpty) payload['observations'] = obs;
    return payload;
  }

  /// Valida el campo de cantidad a distribuir contra lo pendiente.
  static String? validateQuantity(String? value, num maxPending) {
    final n = num.tryParse((value ?? '').trim());
    if (n == null) return 'Número inválido';
    if (n <= 0) return 'La cantidad debe ser mayor a 0';
    if (n > maxPending) {
      return 'La cantidad excede lo pendiente de distribuir ($maxPending)';
    }
    return null;
  }

  /// Cantidad enviada a otros almacenes por cross docking (SPEC-078).
  static num crossdockedQuantity(Map<String, dynamic> line) =>
      num.tryParse((line['crossdocked_quantity'] ?? '0').toString()) ?? 0;

  // ---------------------------------------------------------------------
  // SPEC-078: punto B (envío a otro almacén por cross docking)
  // ---------------------------------------------------------------------

  /// Normaliza la respuesta de `GET lines/{line}/other-warehouses`
  /// (`{"data": {"needs": [...], "attended": [...], "others": [...]}}`).
  /// Siempre devuelve las tres claves; descarta items sin `warehouse.id`.
  static Map<String, List<Map<String, dynamic>>> parseOtherWarehouses(
      dynamic res) {
    final data = res is Map && res['data'] is Map ? res['data'] as Map : res;
    List<Map<String, dynamic>> group(String key) {
      final raw = data is Map ? data[key] : null;
      if (raw is! List) return [];
      return raw
          .whereType<Map>()
          .where((e) => e['warehouse'] is Map && e['warehouse']['id'] != null)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    return {
      'needs': group('needs'),
      'attended': group('attended'),
      'others': group('others'),
    };
  }

  /// Cantidad a proponer al pulsar "Enviar aquí": la sugerida por el backend
  /// limitada a lo pendiente (entero hacia abajo, porque el punto B solo
  /// admite enteros). Devuelve 0 si no hay nada que proponer.
  static int suggestedCrossdockQty(Map<String, dynamic> item, num pending) {
    final suggested =
        num.tryParse((item['suggested_qty'] ?? '0').toString()) ?? 0;
    final maxInt = pending.floor();
    final n = suggested.floor();
    final capped = n > maxInt ? maxInt : n;
    return capped < 0 ? 0 : capped;
  }

  /// Valor numérico de un umbral (`thresholds.min|reorder|max`). `null` si no
  /// viene informado.
  static num? threshold(Map<String, dynamic> item, String key) {
    final t = item['thresholds'];
    if (t is! Map || t[key] == null) return null;
    return num.tryParse(t[key].toString());
  }

  static bool isFlag(dynamic v) => v == true || v == 1 || v == '1';

  /// Ordena los almacenes destino del punto B: primero los de `needs` (en su
  /// orden) y después el resto, excluyendo siempre el de la recepción.
  static List<Map<String, dynamic>> orderDestinationWarehouses({
    required List warehouses,
    required List<Map<String, dynamic>> needs,
    dynamic excludeWarehouseId,
  }) {
    final needIds = needs
        .map((n) => (n['warehouse'] as Map)['id']?.toString())
        .whereType<String>()
        .toList();
    final all = warehouses
        .whereType<Map>()
        .where((w) =>
            w['id'] != null &&
            w['id'].toString() != excludeWarehouseId?.toString())
        .map((w) => Map<String, dynamic>.from(w))
        .toList();
    final first = <Map<String, dynamic>>[];
    for (final id in needIds) {
      final match = all.where((w) => w['id'].toString() == id);
      if (match.isNotEmpty) first.add(match.first);
    }
    final rest =
        all.where((w) => !needIds.contains(w['id'].toString())).toList();
    return [...first, ...rest];
  }

  /// Plazo por defecto para confirmar la llegada (días), igual que
  /// `SgaArticleTransfer::DEFAULT_CONFIRM_DAYS` en el backend.
  static const int defaultConfirmDays = 3;

  /// Body para `POST lines/{line}/crossdock`. Los opcionales vacíos se omiten.
  ///
  /// Ampliación SPEC-078: el backend exige el `group_uuid` reservado al
  /// imprimir el albarán y `qr_confirmed` (se envía `'1'`, que `accepted`
  /// acepta también en multipart).
  static Map<String, dynamic> buildCrossdockPayload({
    required dynamic warehouseToId,
    required dynamic stagingSlotId,
    required int quantity,
    required String datetime,
    required String groupUuid,
    required int confirmDays,
    String? vehiclePlate,
    String? observations,
    String? printedAt,
    int? printCopies,
  }) {
    final payload = <String, dynamic>{
      'id_warehouse_to': warehouseToId,
      'staging_slot_id': stagingSlotId,
      'quantity': quantity,
      'datetime': datetime,
      'group_uuid': groupUuid.trim(),
      'qr_confirmed': '1',
      'confirm_days': confirmDays,
    };
    final plate = vehiclePlate?.trim() ?? '';
    if (plate.isNotEmpty) payload['vehicle_plate'] = plate;
    final obs = observations?.trim() ?? '';
    if (obs.isNotEmpty) payload['observations'] = obs;
    final printed = printedAt?.trim() ?? '';
    if (printed.isNotEmpty) payload['printed_at'] = printed;
    if (printCopies != null && printCopies >= 1) {
      payload['print_copies'] = printCopies;
    }
    return payload;
  }

  /// `payload` de `POST labels/qr/render` con `type: 'crossdocking_order'`
  /// para imprimir el albarán ANTES de crear el envío. El artículo sale de
  /// la línea de recepción (`reception_line_id`). Con [groupUuid] (ya
  /// reservado en una impresión anterior) el backend lo reutiliza.
  static Map<String, dynamic> buildCrossdockRenderPayload({
    required dynamic warehouseToId,
    required dynamic receptionLineId,
    required int quantity,
    required String datetime,
    required int confirmDays,
    String? vehiclePlate,
    String? observations,
    String? groupUuid,
  }) {
    final payload = <String, dynamic>{
      'id_warehouse_to': warehouseToId,
      'vehicle_plate': vehiclePlate?.trim() ?? '',
      'datetime': datetime,
      'observations': observations?.trim() ?? '',
      'confirm_days': confirmDays,
      'articles': [
        {'reception_line_id': receptionLineId, 'quantity': quantity},
      ],
    };
    final uuid = groupUuid?.trim() ?? '';
    if (uuid.isNotEmpty) payload['group_uuid'] = uuid;
    return payload;
  }

  /// Valida el plazo para confirmar la llegada: entero ≥ 1 (máx. 365, como
  /// el backend).
  static String? validateConfirmDays(String? value) {
    final n = int.tryParse((value ?? '').trim());
    if (n == null) return 'Indica un número entero de días';
    if (n < 1) return 'El plazo tiene que ser de al menos 1 día';
    if (n > 365) return 'El plazo no puede superar 365 días';
    return null;
  }

  /// Datos impresos en el albarán. Si cambian después de imprimir hay que
  /// reimprimir (con el mismo `group_uuid`) antes de enviar.
  static Map<String, String> crossdockPrintSnapshot({
    required dynamic warehouseToId,
    required String quantity,
    required String datetime,
    required String confirmDays,
    String? vehiclePlate,
    String? observations,
  }) {
    return {
      'id_warehouse_to': warehouseToId?.toString() ?? '',
      'quantity': quantity.trim(),
      'datetime': datetime,
      'confirm_days': confirmDays.trim(),
      'vehicle_plate': vehiclePlate?.trim() ?? '',
      'observations': observations?.trim() ?? '',
    };
  }

  /// `true` si hay albarán impreso ([printed] no nulo) y algún dato impreso
  /// ha cambiado. Sin impresión previa no hay nada que comparar (`false`).
  static bool crossdockSnapshotChanged(
      Map<String, String>? printed, Map<String, String> current) {
    if (printed == null) return false;
    if (printed.length != current.length) return true;
    for (final entry in current.entries) {
      if (printed[entry.key] != entry.value) return true;
    }
    return false;
  }

  /// `group_uuid` de la respuesta de `POST labels/qr/render`.
  static String parseRenderGroupUuid(dynamic res) =>
      parseCrossdockGroupUuid(res);

  /// Traslados vencidos sin confirmar de un item de `other-warehouses`
  /// (`overdue_transfers`). Descarta lo que no sea un Map.
  static List<Map<String, dynamic>> parseOverdueTransfers(
      Map<String, dynamic> item) {
    final raw = item['overdue_transfers'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Unidades vencidas sin confirmar: `overdue_qty` o, si no viene, la suma
  /// de las cantidades de `overdue_transfers`.
  static num overdueQty(Map<String, dynamic> item) {
    final raw = num.tryParse(item['overdue_qty']?.toString() ?? '');
    if (raw != null) return raw;
    return parseOverdueTransfers(item).fold<num>(
        0, (sum, t) => sum + (num.tryParse(t['quantity']?.toString() ?? '') ?? 0));
  }

  /// Aviso para un almacén con traslados vencidos sin confirmar:
  /// "Traslado sin confirmar desde dd/MM · vencido el dd/MM HH:mm (N uds)".
  /// Usa la salida más antigua y el plazo que venció primero. Cadena vacía
  /// si no hay traslados vencidos.
  static String overdueWarning(Map<String, dynamic> item) {
    final transfers = parseOverdueTransfers(item);
    if (transfers.isEmpty) return '';
    DateTime? since;
    DateTime? deadline;
    for (final t in transfers) {
      final d = parseDate(t['transfer_date']);
      if (d != null && (since == null || d.isBefore(since))) since = d;
      final dl = parseDate(t['confirm_deadline_at']);
      if (dl != null && (deadline == null || dl.isBefore(deadline))) {
        deadline = dl;
      }
    }
    String two(int n) => n.toString().padLeft(2, '0');
    final parts = <String>[
      since != null
          ? 'Traslado sin confirmar desde ${two(since.day)}/${two(since.month)}'
          : 'Traslado sin confirmar',
    ];
    if (deadline != null) {
      parts.add('vencido el ${two(deadline.day)}/${two(deadline.month)}'
          ' ${two(deadline.hour)}:${two(deadline.minute)}');
    } else {
      parts.add('vencido');
    }
    final qty = overdueQty(item);
    return '${parts.join(' · ')} ($qty uds)';
  }

  /// Fecha del backend (`yyyy-MM-dd HH:mm:ss` o ISO 8601). Las que vienen en
  /// UTC se pasan a hora local. `null` si no se puede leer.
  static DateTime? parseDate(dynamic value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value.toString().trim());
    if (parsed == null) return null;
    return parsed.isUtc ? parsed.toLocal() : parsed;
  }

  /// Valida la cantidad del punto B: entero, mayor que 0 y ≤ lo pendiente.
  static String? validateCrossdockQuantity(String? value, num maxPending) {
    final n = num.tryParse((value ?? '').trim());
    if (n == null) return 'Número inválido';
    if (n != n.truncate()) {
      return 'La cantidad a enviar a otro almacén tiene que ser un número entero';
    }
    if (n <= 0) return 'La cantidad debe ser mayor a 0';
    if (n > maxPending) {
      return 'La cantidad excede lo pendiente de distribuir ($maxPending)';
    }
    return null;
  }

  /// `group_uuid` de la respuesta 201 de `POST lines/{line}/crossdock`.
  static String parseCrossdockGroupUuid(dynamic res) {
    final data = res is Map ? res['data'] : null;
    return data is Map ? (data['group_uuid']?.toString() ?? '') : '';
  }

  /// Fecha y hora en el formato que espera el backend (`yyyy-MM-dd HH:mm`).
  static String formatDateTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}'
        ' ${two(dt.hour)}:${two(dt.minute)}';
  }

  /// Extrae un mensaje legible de un cuerpo de error 422 ya decodificado
  /// (`{"errors": {"field": ["msg"]}}`, `{"errors": "msg"}` o `{"message":
  /// "msg"}`). Devuelve un mensaje genérico si no reconoce la forma.
  static String extractErrorMessage(dynamic decodedBody) {
    if (decodedBody is! Map) {
      return decodedBody?.toString() ?? 'Error desconocido';
    }
    final errors = decodedBody['errors'];
    if (errors is String && errors.trim().isNotEmpty) return errors;
    if (errors is Map) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) return value.first.toString();
        if (value is String && value.trim().isNotEmpty) return value;
      }
    }
    final message = decodedBody['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    return 'Error desconocido';
  }
}
