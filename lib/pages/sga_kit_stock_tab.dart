import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_kit_consume_sheet.dart';
import 'package:flutter_application_1/components/sga_kit_disintegrate_sheet.dart';
import 'package:flutter_application_1/components/sga_kit_extract_sheet.dart';
import 'package:flutter_application_1/components/sga_kit_repair_sheet.dart';
import 'package:flutter_application_1/components/sga_kit_transfer_sheet.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class SgaKitStockTab extends StatefulWidget {
  final bool reload;

  const SgaKitStockTab({super.key, required this.reload});

  @override
  State<SgaKitStockTab> createState() => _SgaKitStockTabState();
}

class _SgaKitStockTabState extends State<SgaKitStockTab> {
  bool _reload = false;

  @override
  void didUpdateWidget(covariant SgaKitStockTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reload != oldWidget.reload) {
      setState(() => _reload = !_reload);
    }
  }

  Widget _btn(
      {required String label,
      required Color color,
      required VoidCallback onPressed}) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: const TextStyle(fontSize: 11),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label),
    );
  }

  Map<String, dynamic> _formatKit(dynamic element) {
    final Map raw = element is Map ? element : {};
    final kit = (raw['kit'] as Map?) ?? {};
    final slot = (raw['slot'] as Map?) ?? {};
    final extractions = raw['extractions'];
    final bool incomplete = raw['is_incomplete'] == true ||
        (extractions is List && extractions.isNotEmpty);
    final bool allowPartial = kit['allow_partial_disintegration'] == true;
    final kitName = kit['name']?.toString() ?? '—';
    final warehouseId = slot['warehouse_id'];

    final formatted = <String, dynamic>{
      '#all': raw,
      'Kit': kitName,
      'SKU': kit['sku_code']?.toString() ?? '—',
      'Uds.': raw['quantity']?.toString() ?? '—',
      'Slot': slot['code']?.toString() ?? '—',
      'Almacén': (slot['warehouse'] as Map?)?['name']?.toString() ?? '—',
      'Estado': incomplete ? 'Incompleto' : 'Completo',
    };

    formatted['Acciones'] = Builder(
      builder: (ctx) => Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          if (!incomplete)
            _btn(
              label: 'Consumir',
              color: Colors.green.shade600,
              onPressed: () async {
                final result = await showModalBottomSheet<bool>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => SgaKitConsumeSheet(kitStock: raw),
                );
                if (result == true && mounted) {
                  setState(() => _reload = !_reload);
                }
              },
            ),
          if (allowPartial)
            _btn(
              label: 'Extraer',
              color: Colors.orange.shade700,
              onPressed: () async {
                final result = await showModalBottomSheet<bool>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => SgaKitExtractSheet(
                    kitStock: raw,
                    warehouseId: warehouseId,
                  ),
                );
                if (result == true && mounted) {
                  setState(() => _reload = !_reload);
                }
              },
            ),
          if (incomplete)
            _btn(
              label: 'Reparar',
              color: Colors.blue.shade600,
              onPressed: () async {
                final result = await showModalBottomSheet<bool>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => SgaKitRepairSheet(kitStock: raw),
                );
                if (result == true && mounted) {
                  setState(() => _reload = !_reload);
                }
              },
            ),
          _btn(
            label: 'Trasladar',
            color: Colors.indigo.shade500,
            onPressed: () async {
              final result = await showModalBottomSheet<bool>(
                context: ctx,
                isScrollControlled: true,
                builder: (_) => SgaKitTransferSheet.fromKitStock(raw),
              );
              if (result == true && mounted) {
                setState(() => _reload = !_reload);
              }
            },
          ),
          _btn(
            label: 'Desintegrar',
            color: Colors.red.shade600,
            onPressed: () async {
              final result = await showModalBottomSheet<bool>(
                context: ctx,
                isScrollControlled: true,
                builder: (_) => SgaKitDisintegrateSheet(kitStock: raw),
              );
              if (result == true && mounted) {
                setState(() => _reload = !_reload);
              }
            },
          ),
        ],
      ),
    );

    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Kits',
      urlGet: 'api/v1/sga/kits/stock/list',
      baseApp: true,
      reload: _reload,
      longstring: 50,
      onClick: (element) async {},
      format: _formatKit,
    );
  }
}
