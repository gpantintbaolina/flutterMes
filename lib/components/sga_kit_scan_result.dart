import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_kit_transfer_sheet.dart';

/// Extrae los kits de la respuesta de `api/v1/sga/articles/search-by-code`
/// (clave de primer nivel `kits`, fuera de `data`) o de
/// `api/v1/sga/kits/search-by-code` (`data`).
List<Map<String, dynamic>> sgaKitsFromSearchResponse(dynamic res) {
  if (res is! Map) return [];
  final raw = res['kits'] is List
      ? res['kits'] as List
      : (res['data'] is List ? res['data'] as List : const []);
  return raw
      .whereType<Map>()
      .where((e) => e['type'] == 'kit' || e['kit'] is Map)
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

String _fmtQty(dynamic v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null) return '${v ?? ''}';
  return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
}

/// Tarjeta de un kit leído por código: nombre, SKU, receta y stock por hueco.
/// Cada hueco permite abrir la reubicación del lote ([SgaKitTransferSheet]).
///
/// [onSelectSlotStock] (opcional) añade un botón por hueco con
/// [selectLabel]; lo usa el traslado entre almacenes para elegir el lote.
class SgaKitScanResultCard extends StatelessWidget {
  final Map<String, dynamic> result;
  final dynamic onlyWarehouseId;
  final void Function(Map<String, dynamic> slotStock)? onSelectSlotStock;
  final String selectLabel;
  final VoidCallback? onTransferred;

  const SgaKitScanResultCard({
    super.key,
    required this.result,
    this.onlyWarehouseId,
    this.onSelectSlotStock,
    this.selectLabel = 'Seleccionar',
    this.onTransferred,
  });

  Future<void> _openTransfer(BuildContext context, Map kit, Map ss) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SgaKitTransferSheet(
        kitStockId: ss['kit_stock_id'],
        kitId: kit['id'],
        kitName: kit['name']?.toString() ?? '—',
        kitSku: kit['sku_code']?.toString() ?? '',
        warehouseId: ss['warehouse_id'],
        originSlotId: ss['slot_id'],
        slotCode: ss['slot_code']?.toString() ?? '',
        availableQty: (ss['quantity'] is num)
            ? ss['quantity'] as num
            : (num.tryParse('${ss['quantity']}') ?? 0),
        incomplete: ss['is_incomplete'] == true,
      ),
    );
    if (ok == true) onTransferred?.call();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final kit = (result['kit'] as Map?) ?? {};
    final items = (kit['items'] as List?) ?? const [];
    var slotStocks = ((result['slot_stocks'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    if (onlyWarehouseId != null) {
      slotStocks = slotStocks
          .where((s) => '${s['warehouse_id']}' == '$onlyWarehouseId')
          .toList();
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: primary.withOpacity(0.08),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.all_inbox_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kit['name']?.toString() ?? '—',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('SKU: ${kit['sku_code'] ?? '—'}',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade700)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text('KIT',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Text('Receta',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700)),
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Text('Sin artículos',
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
          ...items.whereType<Map>().map((it) {
            final art = (it['article'] as Map?) ?? {};
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [art['sku_code'], art['short_desc']]
                          .where((e) => e != null && '$e'.isNotEmpty)
                          .join(' — '),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  Text('x${_fmtQty(it['quantity'])}',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
              ),
            );
          }),
          const Divider(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text('Stock por ubicación',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700)),
          ),
          if (slotStocks.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 6, 14, 12),
              child: Text('Sin stock montado',
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
          ...slotStocks.map((ss) {
            final ccRaw = ss['cost_center']?.toString().trim() ?? '';
            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined,
                      size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ss['slot_code']?.toString() ?? '—',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600)),
                        Text(
                          [
                            ss['warehouse']?.toString() ?? '',
                            if (ccRaw.isNotEmpty) 'CECO $ccRaw',
                          ].where((e) => e.isNotEmpty).join(' · '),
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  Text('${_fmtQty(ss['quantity'])} uds.',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 6),
                  if (onSelectSlotStock != null)
                    TextButton(
                      onPressed: () =>
                          onSelectSlotStock!(Map<String, dynamic>.from(ss)),
                      child: Text(selectLabel),
                    )
                  else
                    TextButton.icon(
                      onPressed: () => _openTransfer(context, kit, ss),
                      icon: const Icon(Icons.swap_horiz, size: 16),
                      label: const Text('Trasladar'),
                    ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Muestra los kits leídos en un bottom sheet.
Future<void> showSgaKitScanResultSheet(
  BuildContext context,
  List<Map<String, dynamic>> kits, {
  dynamic onlyWarehouseId,
  void Function(Map<String, dynamic> kitResult, Map<String, dynamic> slotStock)?
      onSelectSlotStock,
  String selectLabel = 'Seleccionar',
  VoidCallback? onTransferred,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Kit encontrado',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: kits
                    .map((k) => SgaKitScanResultCard(
                          result: k,
                          onlyWarehouseId: onlyWarehouseId,
                          selectLabel: selectLabel,
                          onSelectSlotStock: onSelectSlotStock == null
                              ? null
                              : (ss) {
                                  Navigator.of(ctx).pop();
                                  onSelectSlotStock(k, ss);
                                },
                          onTransferred: () {
                            Navigator.of(ctx).pop();
                            onTransferred?.call();
                          },
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
