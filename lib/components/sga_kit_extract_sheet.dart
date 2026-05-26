import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaKitExtractSheet extends StatefulWidget {
  final Map kitStock;
  final dynamic warehouseId;

  const SgaKitExtractSheet({
    super.key,
    required this.kitStock,
    required this.warehouseId,
  });

  @override
  State<SgaKitExtractSheet> createState() => _SgaKitExtractSheetState();
}

class _SgaKitExtractSheetState extends State<SgaKitExtractSheet> {
  dynamic _selectedArticleId;
  double _quantity = 1;
  Map? _destSlot;
  bool _saving = false;

  // ── Computed ───────────────────────────────────────────────

  List<Map<String, dynamic>> get _components {
    final kit = (widget.kitStock['kit'] as Map?) ?? {};
    final items = (kit['items'] as List?) ?? [];
    final stockQty = ((widget.kitStock['quantity'] as num?) ?? 1).toDouble();
    final extractions = (widget.kitStock['extractions'] as List?) ?? [];

    return items.cast<Map>().map((item) {
      final articleId = item['article_id'];
      final extracted = extractions
          .cast<Map>()
          .where((e) => e['article_id'] == articleId)
          .fold(0.0, (s, e) => s + ((e['quantity'] as num?) ?? 0));
      final totalInKit = ((item['quantity'] as num?) ?? 0) * stockQty;
      final remaining = (totalInKit - extracted).clamp(0.0, double.infinity);
      final article = (item['article'] as Map?) ?? {};
      return <String, dynamic>{
        'article_id': articleId,
        'article_name': article['short_desc']?.toString() ?? '#$articleId',
        'article_sku': article['sku_code']?.toString() ?? '',
        'total_in_kit': totalInKit,
        'extracted': extracted,
        'remaining': remaining,
      };
    }).toList();
  }

  Map<String, dynamic>? get _selectedComp => _selectedArticleId == null
      ? null
      : _components
          .where((c) => c['article_id'] == _selectedArticleId)
          .firstOrNull;

  String? get _quantityError {
    if (_quantity <= 0) return 'Debe ser mayor que 0';
    final comp = _selectedComp;
    if (comp != null && _quantity > (comp['remaining'] as double)) {
      return 'Máximo disponible: ${(comp['remaining'] as double).toStringAsFixed(2)}';
    }
    return null;
  }

  // ── Acciones ───────────────────────────────────────────────

  void _selectArticle(Map<String, dynamic> comp) {
    setState(() {
      _selectedArticleId = comp['article_id'];
      _quantity = (comp['remaining'] as double) > 0 ? 1 : 0;
    });
  }

  Future<void> _pickDestSlot() async {
    final warehouseId = widget.warehouseId ??
        (widget.kitStock['slot'] as Map?)?['warehouse_id'];
    final slot = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: warehouseId,
        fetchingSlots:
            'api/v1/sga/location/slots/list?paginate=80&exclude_kit_forbidden=1'
            '${warehouseId != null ? '&warehouse_id=$warehouseId' : ''}',
      ),
    );
    if (slot != null && mounted) setState(() => _destSlot = slot);
  }

  Future<void> _submit() async {
    if (_selectedArticleId == null || _quantityError != null) return;
    if (_destSlot == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Selecciona un slot destino'));
      return;
    }

    setState(() => _saving = true);
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/extract',
        jsonData: FormData.fromMap({
          'kit_stock_id': widget.kitStock['id'],
          'article_id': _selectedArticleId,
          'quantity': _quantity,
          'dest_slot_id': _destSlot!['id'],
        }),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Artículo extraído correctamente'));
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final kit = (widget.kitStock['kit'] as Map?) ?? {};
    final kitName = kit['name']?.toString() ??
        widget.kitStock['kit_name']?.toString() ??
        '—';

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.88,
      child: Column(
        children: [
          _buildHero(kitName),
          Expanded(child: _buildBody()),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildHero(String kitName) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        gradient:
            LinearGradient(colors: [Color(0xFFE65100), Color(0xFFFF9800)]),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.remove_shopping_cart_outlined,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('EXTRACCIÓN PARCIAL',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white70,
                        letterSpacing: 1.0)),
                Text(kitName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white),
                    overflow: TextOverflow.ellipsis),
                const Text(
                    'Extrae un artículo del kit y muévelo a otra ubicación',
                    style: TextStyle(fontSize: 11, color: Colors.white70)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white70, size: 18),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          _buildSection01(),
          if (_selectedComp != null) _buildSection02(),
        ],
      ),
    );
  }

  // 01 · COMPONENTES DISPONIBLES
  Widget _buildSection01() {
    final components = _components;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
              num: '01 · COMPONENTES DISPONIBLES',
              title: 'Selecciona el artículo a extraer'),
          ...components.map((comp) {
            final isSelected = comp['article_id'] == _selectedArticleId;
            final remaining = (comp['remaining'] as double);
            final isEmpty = remaining <= 0;
            final extracted = (comp['extracted'] as double);
            final totalInKit = (comp['total_in_kit'] as double);

            return GestureDetector(
              onTap: isEmpty ? null : () => _selectArticle(comp),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFE8F5E9) : Colors.white,
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF00796B)
                        : const Color(0xFFE8EDF3),
                    width: isSelected ? 1.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Opacity(
                  opacity: isEmpty ? 0.45 : 1.0,
                  child: Row(
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 16,
                        color: isEmpty ? Colors.grey.shade300 : Colors.blueGrey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              comp['article_name']?.toString() ?? '—',
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w500),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if ((comp['article_sku']?.toString() ?? '')
                                .isNotEmpty)
                              Text(comp['article_sku'].toString(),
                                  style: const TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFFE65100))),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Stats
                      _StatChip(
                          label: 'en receta',
                          value: totalInKit.toStringAsFixed(
                              totalInKit == totalInKit.truncate() ? 0 : 2)),
                      if (extracted > 0) ...[
                        const SizedBox(width: 10),
                        _StatChip(
                            label: 'extraído',
                            value:
                                '−${extracted.toStringAsFixed(extracted == extracted.truncate() ? 0 : 2)}',
                            valueColor: const Color(0xFFE65100)),
                      ],
                      const SizedBox(width: 10),
                      Column(
                        children: [
                          const Text('disponible',
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF94A3B8))),
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: remaining > 0
                                  ? const Color(0xFFB2DFDB)
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              remaining.toStringAsFixed(
                                  remaining == remaining.truncate() ? 0 : 2),
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.check_circle,
                            size: 16, color: Color(0xFF00796B)),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // 02 · EXTRACCIÓN (cantidad + destino)
  Widget _buildSection02() {
    final comp = _selectedComp!;
    final maxQty = (comp['remaining'] as double);

    return Container(
      color: const Color(0xFFFAFBFC),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
              num: '02 · EXTRACCIÓN', title: 'Cantidad y slot destino'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Cantidad
              SizedBox(
                width: 140,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    TextFormField(
                      initialValue: _quantity.toStringAsFixed(
                          _quantity == _quantity.truncate() ? 0 : 2),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*')),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Cantidad *',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        isDense: true,
                        errorText: _quantityError,
                      ),
                      onChanged: (v) {
                        final parsed = double.tryParse(v);
                        if (parsed != null) setState(() => _quantity = parsed);
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Máx. ${maxQty.toStringAsFixed(maxQty == maxQty.truncate() ? 0 : 2)}',
                      style: TextStyle(
                          fontSize: 11,
                          color: _quantityError != null
                              ? Colors.red
                              : const Color(0xFF00796B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Slot destino
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Slot destino *',
                      style: TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _pickDestSlot,
                      icon: const Icon(Icons.location_on_outlined, size: 18),
                      label: Text(
                        _destSlot != null
                            ? '${_destSlot!['code'] ?? '—'}'
                            : 'Seleccionar slot',
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    final canSubmit = !_saving &&
        _selectedArticleId != null &&
        _quantityError == null &&
        _destSlot != null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        color: Color(0xFFF8FAFC),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: canSubmit ? _submit : null,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.arrow_forward, size: 16),
            label: const Text('Extraer artículo'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE65100),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String num;
  final String title;

  const _SectionHeader({required this.num, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(num,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF94A3B8),
                  letterSpacing: 0.5)),
          Text(title,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A2332))),
          const SizedBox(height: 6),
          const Divider(color: Color(0xFFE2E8F0)),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _StatChip({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: Color(0xFF94A3B8))),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: valueColor ?? const Color(0xFF1A2332))),
      ],
    );
  }
}
