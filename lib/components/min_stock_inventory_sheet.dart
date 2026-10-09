import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Data shape expected per article in [MinStockInventorySheet.items]:
/// {
///   'articleId': dynamic,
///   'name': String,
///   'code': String,
///   'systemQty': double,
///   'remainingQty': double,
///   'minStock': num,
///   'slots': List<Map<String, dynamic>> where each entry has:
///     { 'slotCode': String, 'stockQty': double, 'selectedQty': double }
/// }
///
/// Con [locationMode] es un inventario de ubicación (p. ej. tras un rechazo de
/// SAP en picking): no hay recogida ni stock mínimo, solo el stock del sistema
/// por hueco; 'remainingQty', 'minStock' y 'selectedQty' no se usan. Lo que se
/// declare distinto genera igualmente una solicitud de ajuste de stock.
class MinStockInventorySheet extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final String title;
  final bool locationMode;
  const MinStockInventorySheet({
    super.key,
    required this.items,
    this.title = 'Inventario — Stock mínimo',
    this.locationMode = false,
  });

  @override
  State<MinStockInventorySheet> createState() => _MinStockInventorySheetState();
}

class _MinStockInventorySheetState extends State<MinStockInventorySheet> {
  late final PageController _pageController;
  int _currentPage = 0;
  late final List<bool?> _validations;
  // One list per article; one controller per slot inside each article
  late final List<List<TextEditingController>> _correctedControllers;
  bool _loadingSubmit = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _validations = List.filled(widget.items.length, null);
    _correctedControllers = List.generate(widget.items.length, (i) {
      final slots = widget.items[i]['slots'] as List<Map<String, dynamic>>;
      return List.generate(slots.length, (_) => TextEditingController());
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (final controllers in _correctedControllers) {
      for (final c in controllers) {
        c.dispose();
      }
    }
    super.dispose();
  }

  bool get _allValidated => _validations.every((v) => v != null);

  Future<void> _guardarInventarioMinStock() async {
    setState(() => _loadingSubmit = true);
    try {
      dynamic warehouseId;
      final articlesData = <Map<String, dynamic>>[];
      final checkedArticleIds = <String>[];

      for (int i = 0; i < widget.items.length; i++) {
        final item = widget.items[i];
        warehouseId ??= item['warehouseId'];

        if (_validations[i] == true) {
          checkedArticleIds.add(item['articleId'].toString());
        } else if (_validations[i] == false) {
          final slots = item['slots'] as List<Map<String, dynamic>>;
          final slotsData = <Map<String, dynamic>>[];
          for (int j = 0; j < slots.length; j++) {
            final qty =
                double.tryParse(_correctedControllers[i][j].text.trim());
            if (qty == null) continue;
            final slotId = slots[j]['slotId'];
            if (slotId == null) continue;
            slotsData.add({'id_slot': slotId, 'quantity': qty});
          }
          if (slotsData.isEmpty) continue;
          articlesData
              .add({'article_id': item['articleId'], 'slots': slotsData});
        }
      }

      if (articlesData.isNotEmpty) {
        await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/sga/inventory/update-stock',
          jsonData: FormData.fromMap({
            'warehouse_id': warehouseId,
            'articles_data': jsonEncode(articlesData),
          }),
          loader: false,
        );
      }

      if (checkedArticleIds.isNotEmpty) {
        try {
          await GetHttpClientCustom().postJsonDio(
            context: context,
            urlPath: 'api/v1/sga/inventory/mark-checked',
            jsonData: FormData.fromMap({
              'warehouse_id': warehouseId,
              'article_ids': jsonEncode(checkedArticleIds),
            }),
            loader: false,
          );
        } catch (_) {}
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Inventario actualizado'),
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
      if (mounted) setState(() => _loadingSubmit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final total = widget.items.length;

    return SafeArea(
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.inventory_2_outlined, color: primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: Colors.grey.shade200),
            const SizedBox(height: 4),

            // Carousel
            SizedBox(
              height: 340,
              child: PageView.builder(
                controller: _pageController,
                itemCount: total,
                onPageChanged: (p) => setState(() => _currentPage = p),
                itemBuilder: (ctx, i) => _buildArticlePage(i, primary),
              ),
            ),

            // Dot indicators
            if (total > 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(total, (i) {
                    final active = i == _currentPage;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: active ? primary : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
              ),

            // Save button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 32.0),
                  child: ElevatedButton.icon(
                    onPressed: (_allValidated && !_loadingSubmit)
                        ? _guardarInventarioMinStock
                        : null,
                    icon: _loadingSubmit
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Enviar resultados'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade200,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArticlePage(int i, Color primary) {
    final item = widget.items[i];
    final name = item['name'] as String;
    final code = item['code'] as String;
    final systemQty = item['systemQty'] as double;
    final locationMode = widget.locationMode;
    final remainingQty = (item['remainingQty'] as num?)?.toDouble() ?? 0;
    final minStock = (item['minStock'] as num?)?.toDouble() ?? 0;
    final slots = item['slots'] as List<Map<String, dynamic>>;
    final validated = _validations[i];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (code.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  code,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
              ),
            Text(
              name,
              style:
                  const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),

            // Stock info row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                border: Border.all(color: Colors.orange.shade200),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  MinStockStatCell(
                      label: 'Stock sistema',
                      value: systemQty.toInt().toString()),
                  if (!locationMode) ...[
                    MinStockStatCell(
                        label: 'Tras recogida',
                        value: remainingQty.toInt().toString(),
                        valueColor: Colors.red.shade700),
                    MinStockStatCell(
                        label: 'Stock mínimo',
                        value: minStock.toInt().toString(),
                        valueColor: Colors.orange.shade700),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Slots
            if (slots.isNotEmpty)
              ...slots.map((s) {
                final slotCode = s['slotCode'] as String;
                final sqty = (s['stockQty'] as double).toInt();
                final sel = (s['selectedQty'] as num?)?.toInt() ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 13, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      if (slotCode.isNotEmpty)
                        Text(slotCode,
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 6),
                      Text(
                          locationMode
                              ? '$sqty uds'
                              : '$sqty uds  →  extrae $sel',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade600)),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Validation question
            Text(
              slots.length == 1
                  ? '¿La posición ${slots[0]['slotCode']} tiene ${(slots[0]['stockQty'] as double).toInt()} unidades?'
                  : '¿Las ${slots.length} posiciones tienen las cantidades indicadas?',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      _validations[i] = true;
                      for (final c in _correctedControllers[i]) {
                        c.clear();
                      }
                    }),
                    style: OutlinedButton.styleFrom(
                      backgroundColor:
                          validated == true ? Colors.green.shade50 : null,
                      side: BorderSide(
                        color: validated == true
                            ? Colors.green
                            : Colors.grey.shade300,
                        width: validated == true ? 1.5 : 1,
                      ),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline,
                            size: 16,
                            color:
                                validated == true ? Colors.green : Colors.grey),
                        const SizedBox(width: 6),
                        Text('Sí',
                            style: TextStyle(
                                color: validated == true
                                    ? Colors.green
                                    : Colors.black87)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _validations[i] = false),
                    style: OutlinedButton.styleFrom(
                      backgroundColor:
                          validated == false ? Colors.red.shade50 : null,
                      side: BorderSide(
                        color: validated == false
                            ? Colors.red
                            : Colors.grey.shade300,
                        width: validated == false ? 1.5 : 1,
                      ),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.cancel_outlined,
                            size: 16,
                            color:
                                validated == false ? Colors.red : Colors.grey),
                        const SizedBox(width: 6),
                        Text('No',
                            style: TextStyle(
                                color: validated == false
                                    ? Colors.red
                                    : Colors.black87)),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Corrected quantity input per slot (only when "No")
            if (validated == false) ...[
              const SizedBox(height: 10),
              ...List.generate(slots.length, (j) {
                final slotCode = slots[j]['slotCode'] as String;
                final sqty = (slots[j]['stockQty'] as double).toInt();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _correctedControllers[i][j],
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: slotCode.isNotEmpty
                          ? 'Cant. real en $slotCode (sistema: $sqty)'
                          : 'Cantidad real (sistema: $sqty)',
                      hintText: '0',
                      prefixIcon:
                          const Icon(Icons.location_on_outlined, size: 18),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 12),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class MinStockStatCell extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const MinStockStatCell({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: valueColor ?? Colors.black87)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
      ],
    );
  }
}
