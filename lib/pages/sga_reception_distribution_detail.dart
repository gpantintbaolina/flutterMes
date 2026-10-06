/// Formulario de distribución de una línea de recepción (SPEC-057).
///
/// Se muestra como bottom sheet desde [SgaReceptionDistributionList]. Recibe
/// una línea con cantidad pendiente de distribuir desde la zona de
/// recepción común hacia un slot final asociado a su centro de coste. Al
/// distribuir con éxito, cierra el sheet para que la lista se refresque.
///
/// Con [isReturn] el mismo formulario sirve para "Reportar: devolver a
/// proveedor" (igual que en la web): mueve la cantidad a un slot de
/// devoluciones y la descuenta de lo pendiente de la línea.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/is_json.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/pages/sga_reception_distribution_logic.dart';

class SgaReceptionDistributionDetail extends StatefulWidget {
  final Map<String, dynamic> line;
  final bool isReturn;

  const SgaReceptionDistributionDetail(
      {super.key, required this.line, this.isReturn = false});

  @override
  State<SgaReceptionDistributionDetail> createState() =>
      _SgaReceptionDistributionDetailState();
}

class _SgaReceptionDistributionDetailState
    extends State<SgaReceptionDistributionDetail> {
  late Map<String, dynamic> _line;
  Map? _selectedSlot;

  /// `true` mientras [_selectedSlot] sea la sugerencia del backend (último
  /// slot al que se distribuyó el artículo) y no una elección manual.
  bool _slotIsSuggested = false;
  num _qty = 0;
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _obsController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _loadingSubmit = false;

  @override
  void initState() {
    super.initState();
    _line = Map<String, dynamic>.from(widget.line);
    _qty = SgaReceptionDistributionLogic.pendingToDistribute(_line);
    _qtyController.text = _qty.toString();
    if (!widget.isReturn &&
        !SgaReceptionDistributionLogic.isFullyDistributed(_line)) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _fetchSuggestedSlot());
    }
  }

  /// Preselecciona como destino el último slot al que se distribuyó el mismo
  /// artículo. Sin sugerencia o con error no hace nada: el operario elige
  /// el slot a mano como siempre.
  Future<void> _fetchSuggestedSlot() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/albaran/receptions/lines/${_line['id']}/suggested-slot',
        loader: false,
      );
      final slot = SgaReceptionDistributionLogic.parseSuggestedSlot(res);
      // No pisar un slot que el operario ya haya elegido mientras cargaba.
      if (!mounted || slot == null || _selectedSlot != null) return;
      setState(() {
        _selectedSlot = slot;
        _slotIsSuggested = true;
      });
    } catch (_) {}
  }

  void _setQty(num value, num maxPending) {
    final clamped = value < 0 ? 0 : (value > maxPending ? maxPending : value);
    setState(() {
      _qty = clamped;
      _qtyController.text = clamped.toString();
      _qtyController.selection =
          TextSelection.collapsed(offset: _qtyController.text.length);
    });
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _obsController.dispose();
    super.dispose();
  }

  Future<void> _pickSlot() async {
    final warehouseId = SgaReceptionDistributionLogic.warehouseId(_line);
    final costCenter = SgaReceptionDistributionLogic.costCenter(_line);
    final excludeSlotId = SgaReceptionDistributionLogic.currentSlotId(_line);
    // Devoluciones: solo slots de la dependencia 'return', sin centro de
    // coste (son comunes). El backend lo vuelve a validar.
    final fetchingSlots = widget.isReturn
        ? StringBuffer('api/v1/sga/location/slots/dependency/return'
            '?warehouse_id=$warehouseId')
        : StringBuffer(
            'api/v1/sga/location/slots/list?warehouse_id=$warehouseId'
            '&exclude_dependency_keys=reception,quarantine,crossdocking');
    if (!widget.isReturn && costCenter.isNotEmpty) {
      fetchingSlots
          .write('&cost_center=${Uri.encodeQueryComponent(costCenter)}');
    }
    final picked = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: warehouseId,
        fetchingSlots: fetchingSlots.toString(),
        excludeSlotId: excludeSlotId,
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedSlot = picked;
        _slotIsSuggested = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    if (_selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          widget.isReturn
              ? 'Seleccione el slot de devoluciones'
              : 'Seleccione el slot destino'));
      return;
    }
    final qty = num.tryParse(_qtyController.text.trim()) ?? 0;

    setState(() => _loadingSubmit = true);
    try {
      final lineId = _line['id'];
      final payload = SgaReceptionDistributionLogic.buildDistributePayload(
        toSlotId: _selectedSlot!['id'],
        quantity: qty,
        observations: _obsController.text,
      );
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: widget.isReturn
            ? 'api/v1/sga/albaran/receptions/lines/$lineId/return-to-provider'
            : 'api/v1/sga/albaran/receptions/lines/$lineId/distribute',
        jsonData: FormData.fromMap(payload),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
          widget.isReturn
              ? 'Devolución a proveedor registrada'
              : 'Distribución registrada'));
      Navigator.of(context).pop(true);
    } on DioException catch (e) {
      final decoded = isJSON(e.message ?? '');
      final msg = SgaReceptionDistributionLogic.extractErrorMessage(decoded);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(msg));
      }
    } finally {
      if (mounted) setState(() => _loadingSubmit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReturn = widget.isReturn;
    final primary =
        isReturn ? Colors.red.shade700 : Theme.of(context).colorScheme.primary;
    final pending = SgaReceptionDistributionLogic.pendingToDistribute(_line);
    final done = pending <= 0;

    final sku = _line['sku_code']?.toString() ?? '';
    final desc = _line['short_desc']?.toString() ?? '';
    final costCenter = SgaReceptionDistributionLogic.costCenter(_line);
    final total = _line['quantity_validated']?.toString() ?? '0';
    final distributed = _line['distributed_quantity']?.toString() ?? '0';
    final returned =
        num.tryParse(_line['returned_quantity']?.toString() ?? '') ?? 0;
    final slotRaw = _line['slot'];
    final commonSlotCode =
        slotRaw is Map ? (slotRaw['code']?.toString() ?? '') : '';
    final receptionRaw = _line['reception'];
    final idAlbaran = receptionRaw is Map
        ? (receptionRaw['id_albaran']?.toString() ?? '')
        : '';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                          isReturn
                              ? 'Devolver a proveedor'
                              : 'Distribuir línea',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isReturn ? primary : null)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    border: Border.all(color: Colors.grey.shade200),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (sku.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(sku,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey,
                                letterSpacing: 0.5,
                              )),
                        ),
                      if (desc.isNotEmpty)
                        Text(desc,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          _InfoChip(label: 'Validada', value: total),
                          _InfoChip(label: 'Distribuida', value: distributed),
                          if (returned > 0)
                            _InfoChip(label: 'Devuelta', value: '$returned'),
                          _InfoChip(label: 'Pendiente', value: '$pending'),
                          if (costCenter.isNotEmpty)
                            _InfoChip(label: 'C. Coste', value: costCenter),
                          if (commonSlotCode.isNotEmpty)
                            _InfoChip(
                                label: 'Slot común', value: commonSlotCode),
                          if (idAlbaran.isNotEmpty)
                            _InfoChip(label: 'Albarán', value: idAlbaran),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (done)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      border: Border.all(color: Colors.green.shade200),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade600),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text('Línea completamente distribuida',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  )
                else ...[
                  Text(isReturn ? 'Slot de devoluciones' : 'Slot destino',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _pickSlot,
                    icon: const Icon(Icons.place_outlined, size: 18),
                    label: Text(_selectedSlot == null
                        ? (isReturn
                            ? 'Elegir slot de devoluciones'
                            : 'Elegir slot destino')
                        : (_selectedSlot!['denominacion']
                                    ?.toString()
                                    .isNotEmpty ==
                                true
                            ? '${_selectedSlot!['code']} · ${_selectedSlot!['denominacion']}'
                            : '${_selectedSlot!['code']}')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      side: BorderSide(color: primary.withOpacity(0.4)),
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  if (_slotIsSuggested)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(Icons.history,
                              size: 13, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                                'Sugerido: último slot usado para este artículo',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade500)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                      isReturn
                          ? 'Cantidad a devolver'
                          : 'Cantidad a distribuir',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      GestureDetector(
                        onTap:
                            _qty > 0 ? () => _setQty(_qty - 1, pending) : null,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _qty > 0
                                ? primary.withOpacity(0.08)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: _qty > 0
                                    ? primary.withOpacity(0.3)
                                    : Colors.grey.shade200),
                          ),
                          child: Icon(Icons.remove,
                              size: 20,
                              color: _qty > 0 ? primary : Colors.grey.shade300),
                        ),
                      ),
                      Expanded(
                        child: TextFormField(
                          controller: _qtyController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8)),
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 10),
                            isDense: true,
                          ),
                          onChanged: (v) {
                            final n = num.tryParse(v.trim());
                            if (n == null) return;
                            if (n > pending) {
                              _setQty(pending, pending);
                            } else {
                              setState(() => _qty = n < 0 ? 0 : n);
                            }
                          },
                          validator: (v) =>
                              SgaReceptionDistributionLogic.validateQuantity(
                                  v, pending),
                        ),
                      ),
                      GestureDetector(
                        onTap: _qty < pending
                            ? () => _setQty(_qty + 1, pending)
                            : null,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _qty < pending
                                ? primary.withOpacity(0.08)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: _qty < pending
                                    ? primary.withOpacity(0.3)
                                    : Colors.grey.shade200),
                          ),
                          child: Icon(Icons.add,
                              size: 20,
                              color: _qty < pending
                                  ? primary
                                  : Colors.grey.shade300),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Pendiente: $pending unidades',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade500)),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _obsController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: isReturn
                          ? 'Motivo de la devolución (opcional)'
                          : 'Observaciones (opcional)',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadingSubmit ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 46),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: _loadingSubmit
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            isReturn ? 'Devolver a proveedor' : 'Distribuir'),
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;

  const _InfoChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 11.5, color: Colors.black87),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
                fontWeight: FontWeight.w500, color: Colors.black54),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
