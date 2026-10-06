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
  /// distributed_quantity - returned_quantity` (nunca negativo).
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
    final remaining = total - distributed - returned;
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
