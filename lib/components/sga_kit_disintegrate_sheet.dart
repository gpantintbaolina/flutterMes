import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaKitDisintegrateSheet extends StatefulWidget {
  final Map kitStock;

  const SgaKitDisintegrateSheet({super.key, required this.kitStock});

  @override
  State<SgaKitDisintegrateSheet> createState() =>
      _SgaKitDisintegrateSheetState();
}

class _SgaKitDisintegrateSheetState extends State<SgaKitDisintegrateSheet> {
  late int _quantity;
  Map? _destSlot;
  bool _saving = false;
  String? _qtyError;

  int get _maxQty => ((widget.kitStock['quantity'] as num?) ?? 1).toInt();

  bool get _hasExtractions =>
      ((widget.kitStock['extractions'] as List?) ?? []).isNotEmpty;

  bool get _isFullDisintegration => _quantity >= _maxQty - 0.001;

  Map<dynamic, double> get _extractionsByArticle {
    final map = <dynamic, double>{};
    for (final e in (widget.kitStock['extractions'] as List?) ?? []) {
      final id = e['article_id'];
      map[id] = (map[id] ?? 0) + ((e['quantity'] as num?) ?? 0);
    }
    return map;
  }

  List<Map<String, dynamic>> get _componentsToReturn {
    final kit = (widget.kitStock['kit'] as Map?) ?? {};
    final items = (kit['items'] as List?) ?? [];
    final byArticle = _extractionsByArticle;

    return items.cast<Map>().map((item) {
      final articleId = item['article_id'];
      final base = ((item['quantity'] as num?) ?? 0) * _quantity;
      final extracted =
          _isFullDisintegration ? (byArticle[articleId] ?? 0.0) : 0.0;
      final returning = (base - extracted).clamp(0.0, double.infinity);
      final article = (item['article'] as Map?) ?? {};
      return <String, dynamic>{
        'article_id': articleId,
        'name': article['short_desc']?.toString() ?? '#$articleId',
        'sku': article['sku_code']?.toString() ?? '',
        'base': base,
        'extracted': extracted,
        'returning': returning,
      };
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _quantity = 1;
    // Pre-seleccionar slot actual del kit
    final slotId = widget.kitStock['slot_id'];
    if (slotId != null) {
      final slot = widget.kitStock['slot'] as Map?;
      if (slot != null) _destSlot = {'id': slotId, 'code': slot['code'] ?? '—'};
    }
  }

  void _onQuantityChanged(String v) {
    final n = int.tryParse(v);
    setState(() {
      if (n == null || n <= 0) {
        _qtyError = 'Debe ser mayor que 0';
      } else if (n > _maxQty) {
        _qtyError = 'Máximo disponible: $_maxQty';
        _quantity = _maxQty;
      } else {
        _qtyError = null;
        _quantity = n;
      }
    });
  }

  Future<void> _pickDestSlot() async {
    final warehouseId = (widget.kitStock['slot'] as Map?)?['warehouse_id'];
    final slot = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: warehouseId,
        fetchingSlots:
            'api/v1/sga/location/slots?paginate=80&exclude_kit_forbidden=1'
            '${warehouseId != null ? '&warehouse_id=$warehouseId' : ''}',
      ),
    );
    if (slot != null && mounted) setState(() => _destSlot = slot);
  }

  Future<void> _submit() async {
    if (_qtyError != null || _quantity <= 0) return;
    if (_destSlot == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Selecciona el slot destino'));
      return;
    }

    setState(() => _saving = true);
    try {
      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/disintegrate',
        jsonData: {
          'kit_stock_id': widget.kitStock['id'],
          'quantity': _quantity,
          'dest_slot_id': _destSlot!['id'],
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Kit desintegrado correctamente'));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final kit = (widget.kitStock['kit'] as Map?) ?? {};
    final kitName = widget.kitStock['kit_name']?.toString() ??
        kit['name']?.toString() ??
        '—';
    final components = _componentsToReturn;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Column(
        children: [
          _buildHero(kitName),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                children: [
                  if (_hasExtractions) _buildIncompleteAlert(),
                  _buildQuantityAndSlot(),
                  if (components.isNotEmpty)
                    _buildComponentsSection(components),
                ],
              ),
            ),
          ),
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
            LinearGradient(colors: [Color(0xFFB71C1C), Color(0xFFEF5350)]),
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
                const Text('DESINTEGRAR KIT',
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
                const Text('Devuelve los componentes al stock del slot destino',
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

  Widget _buildIncompleteAlert() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7)))),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          border: Border.all(color: Colors.orange.shade300),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_outlined,
                size: 18, color: Colors.orange.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                  children: const [
                    TextSpan(
                        text: 'Kit incompleto: ',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(
                        text:
                            'se han extraído artículos de este kit. Si desintegras todas las unidades, solo se devolverán los componentes que aún están en el kit.'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuantityAndSlot() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Cantidad
              SizedBox(
                width: 150,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: '$_quantity',
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: 'Uds. a desintegrar *',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        isDense: true,
                        errorText: _qtyError,
                      ),
                      onChanged: _onQuantityChanged,
                    ),
                    const SizedBox(height: 4),
                    Text('Disponibles: $_maxQty',
                        style:
                            const TextStyle(fontSize: 11, color: Colors.grey)),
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
                  const SizedBox(height: 4),
                  const Text('Slot donde irán los componentes',
                      style: TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildComponentsSection(List<Map<String, dynamic>> components) {
    final subtitle = _isFullDisintegration && _hasExtractions
        ? 'Descontando extracciones parciales'
        : 'Según receta del kit';

    return Container(
      color: const Color(0xFFFAFBFC),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('COMPONENTES A DEVOLVER',
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF94A3B8),
                  letterSpacing: 0.5)),
          Text(subtitle,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          const SizedBox(height: 6),
          const Divider(color: Color(0xFFE2E8F0)),
          ...components.map((comp) {
            final returning = comp['returning'] as double;
            final extracted = comp['extracted'] as double;
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFE8EDF3)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined,
                      size: 13, color: Colors.blueGrey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(comp['name'].toString(),
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis),
                        if ((comp['sku'] as String).isNotEmpty)
                          Text(comp['sku'].toString(),
                              style: const TextStyle(
                                  fontSize: 10.5, color: Color(0xFFE65100))),
                      ],
                    ),
                  ),
                  if (extracted > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        '−${extracted.toStringAsFixed(extracted == extracted.truncate() ? 0 : 2)} extraído',
                        style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFE65100)),
                      ),
                    ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: returning > 0
                          ? const Color(0xFFB2DFDB)
                          : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${returning.toStringAsFixed(returning == returning.truncate() ? 0 : 2)} uds.',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFooter() {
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
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check, size: 16),
            label: const Text('Desintegrar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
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
