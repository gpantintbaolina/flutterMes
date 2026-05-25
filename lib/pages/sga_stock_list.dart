import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_stock_transfer_sheet.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/pages/sga_stock_list_logic.dart';

class SgaStockList extends StatefulWidget {
  const SgaStockList({super.key});

  @override
  State<SgaStockList> createState() => _SgaStockListState();
}

class _SgaStockListState extends State<SgaStockList> {
  bool reloder = false;

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Stock',
      urlGet: 'api/v1/sga/location/slots/stock/list',
      moreFilters:
          '&include_quarantine=true&include_returns=true&slotlocked=true',
      reload: reloder,
      longstring: 50,
      onClick: (element) async {},
      format: (element) {
        final Map raw = element is Map ? element : {};
        final warehouseId = (raw['slot'] as Map?)?['warehouse_id'];
        final originSlotId = raw['slot_id'];
        final articleId = raw['article_id'];
        final availableQty = (raw['quantity'] as num?) ?? 0;
        final articleName =
            (raw['article'] as Map?)?['short_desc']?.toString() ?? '—';
        final slotCode = (raw['slot'] as Map?)?['code']?.toString() ?? '—';

        final formatted = SgaStockListLogic.formatElement(
            raw is Map<String, dynamic> ? raw : Map<String, dynamic>.from(raw));

        if (formatted['#all']['slot']['is_locked'] == true) {
          // Indicar que la ubicación está bloqueada
          // return formatted['Estado'] = Builder(
          //   builder: (ctx) =>
          //       Text('Bloqueada', style: const TextStyle(color: Colors.red)),
          // );
          return formatted; // Oculta el botón para ubicaciones bloqueadas
        }

        if (formatted['#all']['slot']['dependency_id'] == 6) {
          return formatted; // Oculta el botón para dependencias de tipo 6 (cuarentena)
        }

        if (formatted['#all']['slot']['dependency_id'] == 5) {
          // tipo 5 (proveedores)  muestra solo para reincomporación a stock
          formatted['Acciones'] = Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                if (warehouseId == null ||
                    originSlotId == null ||
                    articleId == null) return;
                final result = await showModalBottomSheet<bool>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => SgaStockTransferSheet(
                    warehouseId: warehouseId,
                    originSlotId: originSlotId,
                    articleId: articleId,
                    availableQty: availableQty,
                    articleName: articleName,
                    fetchingSlots:
                        'api/v1/sga/location/slots/free?paginate=15&warehouse_id=$warehouseId',
                    slotCode: slotCode,
                  ),
                );
                if (result == true && mounted) {
                  setState(() => reloder = !reloder);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.onPrimary,
                foregroundColor: Theme.of(ctx).colorScheme.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                textStyle: const TextStyle(fontSize: 12),
              ),
              child: const Text('Reincomporación a stock'),
            ),
          );
          return formatted; // Oculta el botón para dependencias de tipo 6 (cuarentena)
        } else {
          formatted['Acciones'] = Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                if (warehouseId == null ||
                    originSlotId == null ||
                    articleId == null) return;
                final result = await showModalBottomSheet<bool>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => SgaStockTransferSheet(
                    warehouseId: warehouseId,
                    originSlotId: originSlotId,
                    articleId: articleId,
                    availableQty: availableQty,
                    fetchingSlots:
                        'api/v1/sga/location/slots/dependency/return/paginated?paginate=15&warehouse_id=$warehouseId',
                    articleName: articleName,
                    slotCode: slotCode,
                  ),
                );
                if (result == true && mounted) {
                  setState(() => reloder = !reloder);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.onPrimary,
                foregroundColor: Theme.of(ctx).colorScheme.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                textStyle: const TextStyle(fontSize: 12),
              ),
              child: const Text('Reenvío a proveedores'),
            ),
          );
          return formatted;
        }
      },
    );
  }
}
