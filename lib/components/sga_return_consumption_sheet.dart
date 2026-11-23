/// Devolución de artículos consumidos al stock (SPEC-063).
///
/// El centro de coste se elige de la misma lista que el de un slot (vacío, K
/// o F) y el slot destino debe tener ese mismo centro — se filtra al elegirlo,
/// igual que en SPEC-062. TOBALINA-1043: sin centro de coste la devolución se
/// envía a SAP (como un ajuste de stock, y si SAP no la acepta no se hace);
/// con K o F no se llama a SAP. Siempre queda una solicitud de ajuste aprobada.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/article_search_picker.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/is_json.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';

class SgaReturnConsumptionSheet extends StatefulWidget {
  const SgaReturnConsumptionSheet({super.key});

  @override
  State<SgaReturnConsumptionSheet> createState() =>
      _SgaReturnConsumptionSheetState();
}

class _SgaReturnConsumptionSheetState extends State<SgaReturnConsumptionSheet> {
  bool _loadingWarehouses = false;
  List<dynamic> _warehouses = [];
  dynamic _selectedWarehouseId;

  /// '' = sin centro de coste (se envía a SAP); 'K' / 'F' = no se envía.
  String _costCenter = '';
  static const List<MapEntry<String, String>> _costCenterOptions = [
    MapEntry('', 'Sin centro de coste (se envía a SAP)'),
    MapEntry('K', 'K'),
    MapEntry('F', 'F'),
  ];
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _obsCtrl = TextEditingController();

  ArticleSearchResult? _selectedArticle;
  Map? _selectedSlot;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchWarehouses());
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchWarehouses() async {
    setState(() => _loadingWarehouses = true);
    try {
      final resp = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
        loader: false,
      );
      final data = resp is Map ? (resp['data'] ?? resp) : resp;
      if (mounted) {
        setState(() {
          _warehouses = data is List ? data : [];
          _selectedWarehouseId =
              sgaDefaultWarehouseId(_warehouses, _selectedWarehouseId);
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingWarehouses = false);
    }
  }

  void _onWarehouseChanged(dynamic id) {
    setState(() {
      _selectedWarehouseId = id;
      _selectedSlot = null;
    });
  }

  bool get _canPickSlot => _selectedWarehouseId != null;

  Future<void> _pickSlot() async {
    if (!_canPickSlot) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Selecciona el almacén primero')),
      );
      return;
    }
    final fetchingSlots = 'api/v1/sga/location/slots/list'
        '?warehouse_id=$_selectedWarehouseId'
        '&cost_center=${Uri.encodeQueryComponent(_costCenter)}'
        '&exclude_dependency_keys=reception,quarantine,crossdocking,return';
    final slot = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: _selectedWarehouseId,
        fetchingSlots: fetchingSlots,
      ),
    );
    if (slot != null && mounted) setState(() => _selectedSlot = slot);
  }

  bool get _canSubmit =>
      !_saving &&
      _selectedWarehouseId != null &&
      _selectedArticle != null &&
      _selectedSlot != null &&
      (num.tryParse(_qtyCtrl.text.trim()) ?? 0) > 0;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final qty = num.tryParse(_qtyCtrl.text.trim()) ?? 0;

    setState(() => _saving = true);
    try {
      final res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/location/slots/${_selectedSlot!['id']}/stock/return-consumption',
        jsonData: FormData.fromMap({
          'article_id': _selectedArticle!.id,
          'quantity': qty,
          'cost_center': _costCenter,
          if (_obsCtrl.text.trim().isNotEmpty)
            'observations': _obsCtrl.text.trim(),
        }),
      );
      if (mounted) {
        final body = res is Response ? res.data : res;
        final data = body is Map ? body['data'] : null;
        final sentToSap = data is Map && data['sent_to_sap'] == true;
        final adjId = data is Map ? data['adjustment_request_id'] : null;
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
            '${sentToSap ? 'Consumo devuelto al stock y enviado a SAP' : 'Consumo devuelto al stock'}'
            '${adjId != null ? ' (ajuste #$adjId aprobado)' : ''}'));
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      final decoded = isJSON(e.message ?? '');
      final msg = _extractErrorMessage(decoded);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(msg));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// `errors` puede venir como string (mensaje de negocio ya redactado) o
  /// como objeto de validación estándar de Laravel (uno por campo).
  String _extractErrorMessage(dynamic decodedBody) {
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

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Drag handle ─────────────────────────────────
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // ── Header ───────────────────────────────────────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.assignment_return_outlined,
                          color: primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Devolver consumo al stock',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text(
                            'Para artículos que se pidieron de más y sobraron',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // ── Info banner: centro de coste y SAP ──────────
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    border: Border.all(color: Colors.amber.shade200),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline,
                          size: 16, color: Colors.amber.shade800),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _costCenter.isEmpty
                              ? 'Sin centro de coste: la devolución se envía a SAP. Si SAP no la acepta, no se registra.'
                              : 'Con centro de coste $_costCenter: no se envía a SAP.',
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.amber.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── 01 · Almacén y centro de coste ──────────────
                const _SectionLabel(
                    num: '01', title: 'Almacén y centro de coste'),
                const SizedBox(height: 10),
                DropdownButtonFormField<dynamic>(
                  value: _selectedWarehouseId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Almacén *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    isDense: true,
                    suffixIcon: _loadingWarehouses
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2)),
                          )
                        : null,
                  ),
                  items: _warehouses
                      .cast<Map>()
                      .map((w) => DropdownMenuItem<dynamic>(
                            value: w['id'],
                            child: Text(w['name']?.toString() ?? '—',
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: _warehouses.isEmpty ? null : _onWarehouseChanged,
                ),
                if (!_loadingWarehouses && _warehouses.isEmpty)
                  const SgaNoWarehouseNotice(),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _costCenter,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Centro de coste',
                    prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
                  items: _costCenterOptions
                      .map((o) => DropdownMenuItem<String>(
                            value: o.key,
                            child: Text(o.value,
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() {
                    _costCenter = v ?? '';
                    _selectedSlot = null;
                  }),
                ),
                const SizedBox(height: 20),
                Divider(height: 1, color: Colors.grey.shade200),
                const SizedBox(height: 20),

                // ── 02 · Artículo y cantidad ─────────────────────
                const _SectionLabel(num: '02', title: 'Artículo y cantidad'),
                const SizedBox(height: 10),
                ArticleSearchPicker(
                  taskId: 0,
                  selected: _selectedArticle,
                  onSelected: (r) => setState(() => _selectedArticle = r),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _qtyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Cantidad a devolver *',
                    prefixIcon: const Icon(Icons.numbers, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 20),
                Divider(height: 1, color: Colors.grey.shade200),
                const SizedBox(height: 20),

                // ── 03 · Ubicación destino ───────────────────────
                const _SectionLabel(num: '03', title: 'Ubicación destino'),
                const SizedBox(height: 10),
                if (_selectedSlot != null)
                  _SelectedSlotCard(
                    slot: _selectedSlot!,
                    primary: primary,
                    onChange: _pickSlot,
                  )
                else ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _pickSlot,
                      icon: const Icon(Icons.location_on_outlined, size: 18),
                      label: const Text('Seleccionar slot destino'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primary,
                        side: BorderSide(color: primary.withOpacity(0.4)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  if (!_canPickSlot)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.arrow_upward,
                              size: 12, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Selecciona el almacén para ver ubicaciones válidas',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade500),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                Divider(height: 1, color: Colors.grey.shade200),
                const SizedBox(height: 20),

                // ── 04 · Observaciones ───────────────────────────
                const _SectionLabel(
                    num: '04', title: 'Observaciones (opcional)'),
                const SizedBox(height: 10),
                TextField(
                  controller: _obsCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText:
                        'Ej. Sobrante de la orden interna INT-2026-A1B2C3',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 24),

                // ── Footer ───────────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _saving ? null : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _canSubmit ? _submit : null,
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.check, size: 18),
                        label:
                            Text(_saving ? 'Guardando…' : 'Devolver al stock'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey.shade300,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String num;
  final String title;

  const _SectionLabel({required this.num, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(num,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade400,
                letterSpacing: 0.5)),
        const SizedBox(width: 6),
        Text(title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _SelectedSlotCard extends StatelessWidget {
  final Map slot;
  final Color primary;
  final VoidCallback onChange;

  const _SelectedSlotCard({
    required this.slot,
    required this.primary,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final code = slot['code']?.toString() ?? '—';
    final denominacion = slot['denominacion']?.toString() ?? '';
    final costCenter = slot['cost_center']?.toString() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.05),
        border: Border.all(color: primary.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle, color: primary, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(code,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                if (denominacion.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(denominacion,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                  ),
                if (costCenter.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('CC $costCenter',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: primary)),
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: onChange,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Cambiar',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
