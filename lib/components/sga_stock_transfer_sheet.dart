import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaStockTransferSheet extends StatefulWidget {
  final dynamic warehouseId;
  final dynamic originSlotId;
  final dynamic articleId;
  final num availableQty;
  final String articleName;
  final String slotCode;
  final String fetchingSlots;

  const SgaStockTransferSheet({
    super.key,
    required this.warehouseId,
    required this.originSlotId,
    required this.articleId,
    required this.fetchingSlots,
    required this.availableQty,
    required this.articleName,
    required this.slotCode,
  });

  @override
  State<SgaStockTransferSheet> createState() => _SgaStockTransferSheetState();
}

class _SgaStockTransferSheetState extends State<SgaStockTransferSheet> {
  late final TextEditingController _qtyCtrl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(
      text: widget.availableQty.toInt().toString(),
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _onSlotSelected(Map slot) async {
    final qtyText = _qtyCtrl.text.trim();
    final qty = double.tryParse(qtyText) ?? 0.0;
    if (qty <= 0) return;

    setState(() => _loading = true);
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/location/slots/${widget.originSlotId}/stock/transfer',
        jsonData: FormData.fromMap({
          'article_id': widget.articleId,
          'quantity': qty,
          'to_slot_id': slot['id'],
        }),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Traslado realizado'),
        );
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickSlot() async {
    final slot = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SgaSlotsPickerSheet(
        warehouseId: widget.warehouseId,
        fetchingSlots: widget.fetchingSlots,
        excludeSlotId: widget.originSlotId,
      ),
    );
    if (slot == null || !mounted) return;
    await _onSlotSelected(slot);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final maxQty = widget.availableQty.toInt();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            const Text(
              'Trasladar artículo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            // Article info card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.05),
                border: Border.all(color: primary.withOpacity(0.18)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.articleName,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 14, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(
                        'Slot origen: ${widget.slotCode}',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                      ),
                      const Spacer(),
                      Text(
                        '$maxQty disponibles',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quantity field
            TextField(
              controller: _qtyCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Cantidad a trasladar',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                isDense: true,
              ),
              onChanged: (v) {
                final n = int.tryParse(v);
                if (n != null && n > maxQty) {
                  _qtyCtrl.text = maxQty.toString();
                  _qtyCtrl.selection = TextSelection.fromPosition(
                    TextPosition(offset: _qtyCtrl.text.length),
                  );
                }
              },
            ),
            const SizedBox(height: 16),

            // Action buttons
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _pickSlot,
                      icon: const Icon(Icons.swap_horiz, size: 18),
                      label: const Text('Seleccionar ubicación destino'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
