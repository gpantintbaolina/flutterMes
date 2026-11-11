/// Lógica pura de la distribución en lote de líneas de recepción ("Finalizar
/// recepción" con varias líneas seleccionadas), igual que la web
/// (`SgaReceptionBulkDistributionDialog.vue`):
///
/// - **Guardar en slot**: cada línea a su slot de este almacén
///   (`POST lines/bulk-distribute`).
/// - **Trasladar a otro almacén**: todas las líneas en un solo envío de cross
///   docking con un único albarán (`POST lines/bulk-crossdock`).
///
/// Todo o nada: si el backend rechaza una línea devuelve 422 con `line_id`.
library;

import 'package:flutter_application_1/pages/sga_reception_distribution_logic.dart';

/// Una fila del lote: la línea, su slot destino y la cantidad.
class SgaBulkRow {
  final Map<String, dynamic> line;
  final num pending;
  Map<String, dynamic>? slot;

  /// `true` mientras [slot] sea la sugerencia (preferente) y no una elección
  /// manual.
  bool suggested;
  List<Map<String, dynamic>> preferredSlots;
  String quantity;

  SgaBulkRow({
    required this.line,
    required this.pending,
    required this.quantity,
    this.slot,
    this.suggested = false,
    this.preferredSlots = const [],
  });

  dynamic get id => line['id'];
}

class SgaReceptionBulkDistributionLogic {
  SgaReceptionBulkDistributionLogic._();

  /// Máximo de líneas por lote (lo limita el backend).
  static const int maxLines = 100;

  /// Se puede seleccionar si le queda algo pendiente de distribuir.
  static bool isSelectable(Map<String, dynamic> line) =>
      SgaReceptionDistributionLogic.pendingToDistribute(line) > 0;

  /// Un traslado sale de la zona de cross docking de UN almacén de recepción.
  static bool sameWarehouse(List<Map<String, dynamic>> lines) {
    if (lines.isEmpty) return false;
    final first = SgaReceptionDistributionLogic.warehouseId(lines.first);
    if (first == null) return false;
    return lines.every((l) =>
        SgaReceptionDistributionLogic.warehouseId(l)?.toString() ==
        first.toString());
  }

  /// Filas iniciales: slot = primera preferente (ya filtrada por almacén y
  /// centro de coste de la línea) y cantidad = lo pendiente (entero en
  /// traslados).
  static List<SgaBulkRow> buildRows(
      List<Map<String, dynamic>> lines, bool crossdock) {
    return lines.map((line) {
      final pending = SgaReceptionDistributionLogic.pendingToDistribute(line);
      final preferred = SgaReceptionDistributionLogic.parsePreferredSlots(
          line['preferred_slots']);
      final qty = crossdock ? pending.floor() : pending;
      return SgaBulkRow(
        line: line,
        pending: pending,
        quantity: _fmt(qty),
        slot: preferred.isNotEmpty ? preferred.first : null,
        suggested: preferred.isNotEmpty,
        preferredSlots: preferred,
      );
    }).toList();
  }

  static String _fmt(num n) =>
      n == n.truncate() ? n.toInt().toString() : n.toString();

  /// Error de cantidad de una fila (`null` si es válida).
  static String? quantityError(SgaBulkRow row, bool crossdock) => crossdock
      ? SgaReceptionDistributionLogic.validateCrossdockQuantity(
          row.quantity, row.pending)
      : SgaReceptionDistributionLogic.validateQuantity(
          row.quantity, row.pending);

  static bool quantitiesValid(List<SgaBulkRow> rows, bool crossdock) =>
      rows.isNotEmpty && rows.every((r) => quantityError(r, crossdock) == null);

  /// Body de `POST lines/bulk-distribute`.
  static Map<String, dynamic> buildDistributePayload(
      List<SgaBulkRow> rows, String? observations) {
    final obs = observations?.trim() ?? '';
    return {
      'lines': rows.map((r) {
        final item = <String, dynamic>{
          'line_id': r.id,
          'to_slot_id': r.slot?['id'],
          'quantity': num.tryParse(r.quantity.trim()) ?? 0,
        };
        if (obs.isNotEmpty) item['observations'] = obs;
        return item;
      }).toList(),
    };
  }

  /// Campos comunes del traslado (albarán y envío).
  static Map<String, dynamic> crossdockFields({
    required dynamic warehouseToId,
    required String datetime,
    required int confirmDays,
    String? vehiclePlate,
    String? observations,
  }) {
    final fields = <String, dynamic>{
      'id_warehouse_to': warehouseToId,
      'datetime': datetime,
      'confirm_days': confirmDays,
    };
    final plate = vehiclePlate?.trim() ?? '';
    if (plate.isNotEmpty) fields['vehicle_plate'] = plate;
    final obs = observations?.trim() ?? '';
    if (obs.isNotEmpty) fields['observations'] = obs;
    return fields;
  }

  /// `payload` de `crossdocking_order` para imprimir UN albarán con todas
  /// las líneas. El backend reserva el `group_uuid`.
  static Map<String, dynamic> buildRenderPayload({
    required Map<String, dynamic> fields,
    required List<SgaBulkRow> rows,
    String? groupUuid,
  }) {
    final payload = <String, dynamic>{
      ...fields,
      'articles': rows
          .map((r) => {
                'reception_line_id': r.id,
                'quantity': int.tryParse(r.quantity.trim()) ?? 0,
              })
          .toList(),
    };
    final uuid = groupUuid?.trim() ?? '';
    if (uuid.isNotEmpty) payload['group_uuid'] = uuid;
    return payload;
  }

  /// Body de `POST lines/bulk-crossdock`.
  static Map<String, dynamic> buildCrossdockPayload({
    required Map<String, dynamic> fields,
    required List<SgaBulkRow> rows,
    required dynamic stagingSlotId,
    required String groupUuid,
    String? printedAt,
    int? printCopies,
  }) {
    final payload = <String, dynamic>{
      ...fields,
      'staging_slot_id': stagingSlotId,
      'group_uuid': groupUuid,
      'qr_confirmed': 1,
      'lines': rows
          .map((r) => {
                'line_id': r.id,
                'quantity': int.tryParse(r.quantity.trim()) ?? 0,
              })
          .toList(),
    };
    if (printedAt != null) payload['printed_at'] = printedAt;
    if (printCopies != null) payload['print_copies'] = printCopies;
    return payload;
  }

  /// Lo que sale impreso en el albarán: si cambia tras imprimir hay que
  /// reimprimir.
  static String printSnapshot({
    required dynamic warehouseToId,
    required dynamic stagingSlotId,
    required String datetime,
    required String confirmDays,
    required String vehiclePlate,
    required String observations,
    required List<SgaBulkRow> rows,
  }) {
    final lines = rows.map((r) => '${r.id}:${r.quantity.trim()}').join(',');
    return [
      warehouseToId ?? '',
      stagingSlotId ?? '',
      datetime,
      confirmDays.trim(),
      vehiclePlate.trim(),
      observations.trim(),
      lines,
    ].join('|');
  }

  /// Línea que ha hecho fallar el lote (422 con `line_id`), o `null`.
  static String? errorLineId(dynamic decodedBody) {
    if (decodedBody is! Map) return null;
    final id = decodedBody['line_id'];
    return id?.toString();
  }
}
