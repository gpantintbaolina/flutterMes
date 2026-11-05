import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Reubicación de un lote de kit dentro del mismo almacén
/// (`POST api/v1/sga/kits/stock/transfer`).
///
/// Sugiere como destino las ubicaciones preferentes del kit
/// (`GET api/v1/sga/kits/{kit}/preferred-slots`) y deja elegir cualquier otra
/// del almacén con el picker de slots.
class SgaKitTransferSheet extends StatefulWidget {
  final dynamic kitStockId;
  final dynamic kitId;
  final String kitName;
  final String kitSku;
  final dynamic warehouseId;
  final dynamic originSlotId;
  final String slotCode;
  final num availableQty;
  final bool incomplete;

  const SgaKitTransferSheet({
    super.key,
    required this.kitStockId,
    required this.kitId,
    required this.kitName,
    this.kitSku = '',
    required this.warehouseId,
    required this.originSlotId,
    required this.slotCode,
    required this.availableQty,
    this.incomplete = false,
  });

  /// Desde una fila de `api/v1/sga/kits/stock/list`.
  factory SgaKitTransferSheet.fromKitStock(Map raw, {Key? key}) {
    final kit = (raw['kit'] as Map?) ?? {};
    final slot = (raw['slot'] as Map?) ?? {};
    final extractions = raw['extractions'];
    final incomplete = raw['is_incomplete'] == true ||
        (extractions is List && extractions.isNotEmpty);
    return SgaKitTransferSheet(
      key: key,
      kitStockId: raw['id'],
      kitId: raw['kit_id'] ?? kit['id'],
      kitName: kit['name']?.toString() ?? '—',
      kitSku: kit['sku_code']?.toString() ?? '',
      warehouseId: slot['warehouse_id'],
      originSlotId: raw['slot_id'] ?? slot['id'],
      slotCode: slot['code']?.toString() ?? '',
      availableQty: (raw['quantity'] as num?) ?? 0,
      incomplete: incomplete,
    );
  }

  @override
  State<SgaKitTransferSheet> createState() => _SgaKitTransferSheetState();
}

class _SgaKitTransferSheetState extends State<SgaKitTransferSheet> {
  late final TextEditingController _qtyCtrl;
  bool _loading = false;
  bool _loadingPreferred = false;
  List<Map<String, dynamic>> _preferred = [];
  Map<String, dynamic>? _dest;

  int get _maxQty => widget.availableQty.toInt();

  int get _qty => int.tryParse(_qtyCtrl.text.trim()) ?? 0;

  String? get _qtyError {
    if (_qty <= 0) return 'Debe ser mayor que 0';
    if (_qty > _maxQty) return 'Máximo disponible: $_maxQty';
    return null;
  }

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(text: _maxQty.toString());
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchPreferred());
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchPreferred() async {
    if (widget.kitId == null) return;
    setState(() => _loadingPreferred = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/kits/${widget.kitId}/preferred-slots'
            '?warehouse_id=${widget.warehouseId ?? ''}'
            '&exclude_slot_id=${widget.originSlotId ?? ''}',
        loader: false,
      );
      final raw = res is Map ? res['data'] : null;
      final list = raw is List
          ? raw
              .whereType<Map>()
              .where((e) => e['id'] != null)
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _preferred = list;
        // No pisar una elección manual.
        if (list.isNotEmpty && _dest == null) _dest = list.first;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingPreferred = false);
    }
  }

  Future<void> _pickSlot() async {
    final slot = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SgaSlotsPickerSheet(
        warehouseId: widget.warehouseId,
        // Los kits se montan sin centro de coste: huecos sin CECO.
        fetchingSlots: 'api/v1/sga/location/slots/list?paginate=15'
            '&warehouse_id=${widget.warehouseId ?? ''}',
        excludeSlotId: widget.originSlotId,
        preferredSlots: _preferred,
      ),
    );
    if (slot == null || !mounted) return;
    setState(() => _dest = Map<String, dynamic>.from(slot));
  }

  Future<void> _submit() async {
    final dest = _dest;
    if (dest == null || _qtyError != null) return;
    setState(() => _loading = true);
    try {
      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/transfer',
        jsonData: {
          'kit_stock_id': widget.kitStockId,
          'quantity': _qty,
          'to_slot_id': dest['id'],
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Kit reubicado correctamente'),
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

  Map? get _destPreferred {
    final dest = _dest;
    if (dest == null) return null;
    for (final p in _preferred) {
      if (p['id'] == dest['id']) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final dest = _dest;
    final destPreferred = _destPreferred;
    final isMain = destPreferred != null &&
        (destPreferred['is_main'] == true || destPreferred['is_main'] == 1);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Trasladar kit',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              // Kit info card
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.05),
                  border: Border.all(color: primary.withOpacity(0.18)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.inventory_2_outlined,
                            size: 16, color: primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.kitName,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (widget.incomplete) const SgaKitIncompleteBadge(),
                      ],
                    ),
                    if (widget.kitSku.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(widget.kitSku,
                          style: TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                              color: Colors.grey.shade600)),
                    ],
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
                          '$_maxQty disponibles',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.incomplete) ...[
                const SizedBox(height: 8),
                Text(
                  'Este lote tiene piezas extraídas: se traslada su contenido '
                  'real (incompleto).',
                  style:
                      TextStyle(fontSize: 11.5, color: Colors.orange.shade800),
                ),
              ],
              const SizedBox(height: 16),

              // Quantity field
              TextField(
                controller: _qtyCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Kits a trasladar',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  isDense: true,
                  errorText: _qtyCtrl.text.isEmpty ? null : _qtyError,
                ),
                onChanged: (v) {
                  final n = int.tryParse(v);
                  if (n != null && n > _maxQty) {
                    _qtyCtrl.text = _maxQty.toString();
                    _qtyCtrl.selection = TextSelection.fromPosition(
                      TextPosition(offset: _qtyCtrl.text.length),
                    );
                  }
                  setState(() {});
                },
              ),
              const SizedBox(height: 12),

              // Destino
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: dest != null
                      ? primary.withOpacity(0.04)
                      : Colors.orange.shade50,
                  border: Border.all(
                      color: dest != null
                          ? primary.withOpacity(0.18)
                          : Colors.orange.shade200),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      dest != null
                          ? Icons.location_on
                          : Icons.location_off_outlined,
                      size: 16,
                      color: dest != null ? primary : Colors.orange.shade600,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dest != null
                                ? 'Destino: ${dest['code'] ?? ''}'
                                    '${(dest['denominacion']?.toString() ?? '').isNotEmpty ? ' · ${dest['denominacion']}' : ''}'
                                : (_loadingPreferred
                                    ? 'Buscando ubicación preferente…'
                                    : 'Sin ubicación destino'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: dest != null
                                  ? primary
                                  : Colors.orange.shade700,
                            ),
                          ),
                          if (destPreferred != null)
                            Row(
                              children: [
                                Icon(isMain ? Icons.star : Icons.star_border,
                                    size: 13, color: Colors.amber.shade700),
                                const SizedBox(width: 3),
                                Text(
                                    isMain
                                        ? 'Preferente principal'
                                        : 'Preferente',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.amber.shade800)),
                              ],
                            ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _loading ? null : _pickSlot,
                      child: Text(
                        dest != null ? 'Cambiar' : 'Seleccionar',
                        style: TextStyle(
                            fontSize: 12,
                            color: primary,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_loading)
                const Center(child: CircularProgressIndicator())
              else
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: dest != null && _qtyError == null
                            ? _submit
                            : (dest == null ? _pickSlot : null),
                        icon: const Icon(Icons.swap_horiz, size: 18),
                        label: Text(dest != null
                            ? 'Trasladar'
                            : 'Seleccionar ubicación destino'),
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
      ),
    );
  }
}

/// Etiqueta "Incompleto" para lotes de kit con piezas extraídas.
class SgaKitIncompleteBadge extends StatelessWidget {
  const SgaKitIncompleteBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.orange.shade100,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'Incompleto',
        style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: Colors.orange.shade900),
      ),
    );
  }
}
