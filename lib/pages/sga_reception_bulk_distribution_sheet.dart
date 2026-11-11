/// Distribución en lote de varias líneas de recepción (igual que la web,
/// `SgaReceptionBulkDistributionDialog.vue`).
///
/// - [crossdock] = `false`: **Guardar en slot**. Cada línea va a su slot de
///   este almacén, precargado con su ubicación preferente y editable.
/// - [crossdock] = `true`: **Trasladar a otro almacén**. Todas las líneas en
///   un solo envío de cross docking con UN albarán: se imprime, se confirma
///   la entrega del QR y se crea.
///
/// Todo o nada: si una línea falla no se guarda ninguna y se marca la fila.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_qr_label_printer.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/is_json.dart';
import 'package:flutter_application_1/pages/sga_reception_bulk_distribution_logic.dart';
import 'package:flutter_application_1/pages/sga_reception_distribution_logic.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaReceptionBulkDistributionSheet extends StatefulWidget {
  final List<Map<String, dynamic>> lines;
  final bool crossdock;

  const SgaReceptionBulkDistributionSheet({
    super.key,
    required this.lines,
    required this.crossdock,
  });

  /// Abre la hoja. Devuelve `true` si se guardó el lote.
  static Future<bool> show(BuildContext context,
      {required List<Map<String, dynamic>> lines,
      required bool crossdock}) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) =>
          SgaReceptionBulkDistributionSheet(lines: lines, crossdock: crossdock),
    );
    return res == true;
  }

  @override
  State<SgaReceptionBulkDistributionSheet> createState() =>
      _SgaReceptionBulkDistributionSheetState();
}

class _SgaReceptionBulkDistributionSheetState
    extends State<SgaReceptionBulkDistributionSheet> {
  late final List<SgaBulkRow> _rows;
  final Map<String, TextEditingController> _qtyCtrls = {};
  final Set<String> _loadingSlot = {};

  /// Mensaje del backend por línea (422 con `line_id`).
  final Map<String, String> _rowErrors = {};
  String? _generalError;
  bool _submitting = false;

  final TextEditingController _obsController = TextEditingController();

  // ── Traslado ──
  List _warehouses = [];
  bool _loadingWarehouses = false;
  String? _destWarehouseId;
  List _stagingSlots = [];
  bool _loadingStaging = false;
  bool _stagingLoaded = false;
  Map? _stagingSlot;
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _confirmDaysController = TextEditingController(
      text: '${SgaReceptionDistributionLogic.defaultConfirmDays}');
  DateTime _departure = DateTime.now();

  String? _printGroupUuid;
  String? _printedAt;
  int? _printCopies;
  String? _printedSnapshot;
  bool _qrConfirmed = false;
  bool _printing = false;

  bool get _isB => widget.crossdock;

  dynamic get _warehouseId => _rows.isEmpty
      ? null
      : SgaReceptionDistributionLogic.warehouseId(_rows.first.line);

  @override
  void initState() {
    super.initState();
    _rows = SgaReceptionBulkDistributionLogic.buildRows(widget.lines, _isB);
    for (final r in _rows) {
      final c = TextEditingController(text: r.quantity);
      c.addListener(() {
        r.quantity = c.text;
        _rowErrors.remove('${r.id}');
        _onPrintedFieldChanged();
      });
      _qtyCtrls['${r.id}'] = c;
    }
    for (final c in [
      _plateController,
      _obsController,
      _confirmDaysController
    ]) {
      c.addListener(_onPrintedFieldChanged);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isB) {
        _fetchWarehouses();
        _fetchStagingSlots();
      } else {
        for (final r in _rows.where((r) => r.slot == null)) {
          _fetchSuggestedSlot(r);
        }
      }
    });
  }

  @override
  void dispose() {
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    _obsController.dispose();
    _plateController.dispose();
    _confirmDaysController.dispose();
    super.dispose();
  }

  // ─── Guardar en slot ────────────────────────────────────────────────────

  /// Sin preferente en la línea: la misma sugerencia que la hoja de una línea.
  Future<void> _fetchSuggestedSlot(SgaBulkRow row) async {
    setState(() => _loadingSlot.add('${row.id}'));
    dynamic res;
    try {
      res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/albaran/receptions/lines/${row.id}/suggested-slot',
        loader: false,
      );
    } catch (_) {}
    if (!mounted) return;
    final slot = SgaReceptionDistributionLogic.parseSuggestedSlot(res);
    final preferred =
        SgaReceptionDistributionLogic.parseSuggestedPreferredSlots(res);
    setState(() {
      _loadingSlot.remove('${row.id}');
      if (preferred.isNotEmpty) row.preferredSlots = preferred;
      // No pisar una elección manual hecha mientras cargaba.
      if (slot != null && row.slot == null) {
        row.slot = slot;
        row.suggested = true;
      }
    });
  }

  Future<void> _pickSlot(SgaBulkRow row) async {
    final warehouseId = SgaReceptionDistributionLogic.warehouseId(row.line);
    final costCenter = SgaReceptionDistributionLogic.costCenter(row.line);
    // Mismas reglas que la hoja de una línea: slots de su centro de coste
    // (vacío = solo slots sin centro de coste), fuera de zonas especiales.
    final fetching = 'api/v1/sga/location/slots/list?warehouse_id=$warehouseId'
        '&exclude_dependency_keys=reception,quarantine,crossdocking'
        '&cost_center=${Uri.encodeQueryComponent(costCenter)}';
    final picked = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: warehouseId,
        fetchingSlots: fetching,
        excludeSlotId: SgaReceptionDistributionLogic.currentSlotId(row.line),
        preferredSlots: row.preferredSlots,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        row.slot = Map<String, dynamic>.from(picked);
        row.suggested = false;
        _rowErrors.remove('${row.id}');
      });
    }
  }

  // ─── Traslado ───────────────────────────────────────────────────────────

  Future<void> _fetchWarehouses() async {
    setState(() => _loadingWarehouses = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list',
        loader: false,
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      if (mounted) setState(() => _warehouses = data);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingWarehouses = false);
    }
  }

  String get _stagingFetchPath =>
      'api/v1/sga/location/slots/dependency/crossdocking'
      '?warehouse_id=$_warehouseId';

  Future<void> _fetchStagingSlots() async {
    setState(() => _loadingStaging = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: _stagingFetchPath,
        loader: false,
      );
      final pagination = res is Map ? res['data'] : null;
      final List data = (pagination is Map && pagination['data'] is List)
          ? pagination['data']
          : (res is Map && res['data'] is List ? res['data'] : []);
      if (mounted) {
        setState(() {
          _stagingSlots = data;
          // Preseleccionado si el almacén solo tiene uno.
          if (data.length == 1 && data.first is Map) {
            _stagingSlot ??= data.first as Map;
          }
        });
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() {
          _loadingStaging = false;
          _stagingLoaded = true;
        });
      }
    }
  }

  Future<void> _pickStagingSlot() async {
    final picked = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: _warehouseId,
        fetchingSlots: _stagingFetchPath,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _stagingSlot = picked);
      _onPrintedFieldChanged();
    }
  }

  Future<void> _pickDeparture() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _departure,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departure),
    );
    if (time == null || !mounted) return;
    setState(() {
      _departure =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
    _onPrintedFieldChanged();
  }

  int get _confirmDays =>
      int.tryParse(_confirmDaysController.text.trim()) ??
      SgaReceptionDistributionLogic.defaultConfirmDays;

  Map<String, dynamic> _crossdockFields() =>
      SgaReceptionBulkDistributionLogic.crossdockFields(
        warehouseToId: _destWarehouseId,
        datetime: SgaReceptionDistributionLogic.formatDateTime(_departure),
        confirmDays: _confirmDays,
        vehiclePlate: _plateController.text,
        observations: _obsController.text,
      );

  String _currentSnapshot() => SgaReceptionBulkDistributionLogic.printSnapshot(
        warehouseToId: _destWarehouseId,
        stagingSlotId: _stagingSlot?['id'],
        datetime: SgaReceptionDistributionLogic.formatDateTime(_departure),
        confirmDays: _confirmDaysController.text,
        vehiclePlate: _plateController.text,
        observations: _obsController.text,
        rows: _rows,
      );

  bool get _printDirty =>
      _printedSnapshot != null && _printedSnapshot != _currentSnapshot();

  /// Si cambia un dato impreso, la confirmación del QR deja de valer.
  void _onPrintedFieldChanged() {
    if (!mounted) return;
    setState(() {
      if (_qrConfirmed && _printDirty) _qrConfirmed = false;
    });
  }

  bool get _canPrint =>
      _isB &&
      !_printing &&
      _destWarehouseId != null &&
      _stagingSlot != null &&
      SgaReceptionDistributionLogic.validateConfirmDays(
              _confirmDaysController.text) ==
          null &&
      SgaReceptionBulkDistributionLogic.quantitiesValid(_rows, true);

  /// Un albarán con todas las líneas; el servidor reserva el `group_uuid` y
  /// las reimpresiones lo reutilizan.
  Future<void> _printAlbaran() async {
    if (!_canPrint) return;
    final copies = await SgaQrCopiesDialog.show(context,
        desc: 'Albarán de cross docking (${_rows.length} líneas)');
    if (!mounted || copies == null) return;
    final snapshot = _currentSnapshot();
    setState(() {
      _printing = true;
      _generalError = null;
    });
    try {
      final result = await printSgaQrLabelPayload(
        context: context,
        type: SgaQrLabelType.crossdockingOrder,
        payload: SgaReceptionBulkDistributionLogic.buildRenderPayload(
          fields: _crossdockFields(),
          rows: _rows,
          groupUuid: _printGroupUuid,
        ),
        copies: copies,
      );
      if (!mounted || result == null) return;
      final uuid = result.groupUuid;
      setState(() {
        if (uuid.isNotEmpty) _printGroupUuid = uuid;
        if (result.printed && uuid.isNotEmpty) {
          _printedAt =
              SgaReceptionDistributionLogic.formatDateTime(DateTime.now());
          _printCopies = copies;
          _printedSnapshot = snapshot;
          _qrConfirmed = false;
        }
      });
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  // ─── Guardar ────────────────────────────────────────────────────────────

  bool get _submitDisabled {
    if (_submitting ||
        !SgaReceptionBulkDistributionLogic.quantitiesValid(_rows, _isB)) {
      return true;
    }
    if (!_isB) return _rows.any((r) => r.slot == null);
    return !_canPrint ||
        _printGroupUuid == null ||
        _printedSnapshot == null ||
        _printDirty ||
        !_qrConfirmed;
  }

  Future<void> _submit() async {
    if (_submitDisabled) return;
    setState(() {
      _submitting = true;
      _rowErrors.clear();
      _generalError = null;
    });
    try {
      final Map<String, dynamic> payload;
      final String url;
      if (_isB) {
        url = 'api/v1/sga/albaran/receptions/lines/bulk-crossdock';
        payload = SgaReceptionBulkDistributionLogic.buildCrossdockPayload(
          fields: _crossdockFields(),
          rows: _rows,
          stagingSlotId: _stagingSlot!['id'],
          groupUuid: _printGroupUuid!,
          printedAt: _printedAt,
          printCopies: _printCopies,
        );
      } else {
        url = 'api/v1/sga/albaran/receptions/lines/bulk-distribute';
        payload = SgaReceptionBulkDistributionLogic.buildDistributePayload(
            _rows, _obsController.text);
      }
      final response = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: url,
        jsonData: FormData.fromMap(payload),
      );
      if (!mounted || response == null) return;
      final n = _rows.length;
      String msg = '$n líneas distribuidas';
      if (_isB) {
        final dest = _warehouses.firstWhere(
            (w) => w is Map && w['id']?.toString() == _destWarehouseId,
            orElse: () => null);
        msg = '$n líneas enviadas a '
            '${dest is Map ? dest['name'] : 'otro almacén'} por cross docking';
      }
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(msg));
      Navigator.of(context).pop(true);
    } on DioException catch (e) {
      final decoded = isJSON(e.message ?? '');
      final msg = SgaReceptionDistributionLogic.extractErrorMessage(decoded);
      final lineId = SgaReceptionBulkDistributionLogic.errorLineId(decoded);
      if (mounted) {
        setState(() {
          if (lineId != null) {
            _rowErrors[lineId] = msg;
          } else {
            _generalError = msg;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(msg));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ─── UI ─────────────────────────────────────────────────────────────────

  InputDecoration _dec(String label, {Widget? suffix}) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
        suffixIcon: suffix,
      );

  String _slotLabel(Map slot) {
    final den = slot['denominacion']?.toString() ?? '';
    return den.isNotEmpty ? '${slot['code']} · $den' : '${slot['code']}';
  }

  Widget _buildRow(SgaBulkRow row, Color primary) {
    final key = '${row.id}';
    final line = row.line;
    final sku = line['sku_code']?.toString() ?? '';
    final desc = line['short_desc']?.toString() ?? '';
    final cc = SgaReceptionDistributionLogic.costCenter(line);
    final error = _rowErrors[key];
    final qtyError = SgaReceptionBulkDistributionLogic.quantityError(row, _isB);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: error != null ? Colors.red.shade50 : Colors.white,
        border: Border.all(
            color: error != null ? Colors.red.shade200 : Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(desc,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            [
              if (sku.isNotEmpty) sku,
              if (cc.isNotEmpty) 'C. Coste $cc',
              'Pendiente ${row.pending}',
            ].join(' · '),
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isB)
                Expanded(
                  flex: 3,
                  child: _loadingSlot.contains(key)
                      ? const Padding(
                          padding: EdgeInsets.only(top: 18),
                          child: LinearProgressIndicator(minHeight: 2),
                        )
                      : OutlinedButton.icon(
                          onPressed: () => _pickSlot(row),
                          icon: Icon(
                              row.suggested
                                  ? Icons.star_outline
                                  : Icons.place_outlined,
                              size: 16),
                          label: Text(
                            row.slot == null
                                ? 'Elegir slot'
                                : _slotLabel(row.slot!),
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: row.slot == null
                                ? Colors.red.shade700
                                : primary,
                            side: BorderSide(
                                color: row.slot == null
                                    ? Colors.red.shade200
                                    : primary.withOpacity(0.4)),
                            minimumSize: const Size(0, 42),
                            alignment: Alignment.centerLeft,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                ),
              if (!_isB) const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _qtyCtrls[key],
                  keyboardType: TextInputType.numberWithOptions(decimal: !_isB),
                  decoration: _dec('Cantidad').copyWith(errorText: qtyError),
                ),
              ),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(error,
                  style: TextStyle(fontSize: 11.5, color: Colors.red.shade700)),
            ),
        ],
      ),
    );
  }

  Widget _buildCrossdockHeader(Color primary) {
    final label = TextStyle(fontSize: 12, color: Colors.grey.shade600);
    final destinations = _warehouses
        .whereType<Map>()
        .where((w) => w['id']?.toString() != _warehouseId?.toString())
        .toList()
      ..sort((a, b) =>
          (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Almacén destino', style: label),
        const SizedBox(height: 6),
        if (_loadingWarehouses && destinations.isEmpty)
          const LinearProgressIndicator(minHeight: 2)
        else
          DropdownButtonFormField<String>(
            value:
                destinations.any((w) => w['id'].toString() == _destWarehouseId)
                    ? _destWarehouseId
                    : null,
            isExpanded: true,
            hint: const Text('Elegir almacén destino'),
            decoration: _dec(''),
            items: destinations
                .map((w) => DropdownMenuItem<String>(
                      value: w['id'].toString(),
                      child: Text(w['name']?.toString() ?? '',
                          overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) {
              setState(() => _destWarehouseId = v);
              _onPrintedFieldChanged();
            },
          ),
        const SizedBox(height: 12),
        Text('Slot de cross docking', style: label),
        const SizedBox(height: 6),
        if (_loadingStaging && !_stagingLoaded)
          const LinearProgressIndicator(minHeight: 2)
        else if (_stagingLoaded && _stagingSlots.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              border: Border.all(color: Colors.orange.shade200),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text('Este almacén no tiene zona de cross docking',
                style: TextStyle(fontSize: 12.5)),
          )
        else
          OutlinedButton.icon(
            onPressed: _pickStagingSlot,
            icon: const Icon(Icons.place_outlined, size: 18),
            label: Text(_stagingSlot == null
                ? 'Elegir slot de cross docking'
                : _slotLabel(_stagingSlot!)),
            style: OutlinedButton.styleFrom(
              foregroundColor: primary,
              side: BorderSide(color: primary.withOpacity(0.4)),
              minimumSize: const Size(double.infinity, 44),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _plateController,
          textCapitalization: TextCapitalization.characters,
          maxLength: 50,
          decoration: _dec('Matrícula del vehículo (opcional)')
              .copyWith(counterText: ''),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: _pickDeparture,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: _dec('Fecha y hora de salida',
                suffix: const Icon(Icons.event, size: 18)),
            child:
                Text(SgaReceptionDistributionLogic.formatDateTime(_departure)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirmDaysController,
          keyboardType: TextInputType.number,
          decoration: _dec('Plazo para confirmar llegada (días)').copyWith(
              errorText: SgaReceptionDistributionLogic.validateConfirmDays(
                  _confirmDaysController.text)),
        ),
      ],
    );
  }

  Widget _buildPrintBlock(Color primary) {
    final printed = _printedSnapshot != null;
    final dirty = _printDirty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Albarán con QR del transportista',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            printed
                ? 'Impreso${_printedAt == null ? '' : ' el $_printedAt'}'
                    '${_printCopies == null ? '' : ' · $_printCopies '
                        '${_printCopies == 1 ? 'copia' : 'copias'}'}'
                : 'Un solo albarán para las ${_rows.length} líneas. '
                    'Imprímelo antes de enviar',
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _canPrint ? _printAlbaran : null,
            icon: _printing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.print, size: 18),
            label: Text(printed ? 'Reimprimir albarán' : 'Imprimir albarán'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primary,
              side: BorderSide(color: primary.withOpacity(0.4)),
              minimumSize: const Size(double.infinity, 44),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
          if (printed && dirty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Reimprime el albarán: has cambiado datos',
                  style:
                      TextStyle(fontSize: 12, color: Colors.orange.shade800)),
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
                'Confirmo que he impreso y entregado el QR al transportista',
                style: TextStyle(fontSize: 13)),
            value: _qrConfirmed,
            onChanged: printed && !dirty
                ? (v) => setState(() => _qrConfirmed = v ?? false)
                : null,
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary =
        _isB ? Colors.purple.shade700 : Theme.of(context).colorScheme.primary;
    final title = _isB
        ? 'Trasladar a otro almacén (${_rows.length})'
        : 'Guardar en slot (${_rows.length})';

    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                child: Row(
                  children: [
                    Icon(_isB ? Icons.swap_horiz : Icons.place_outlined,
                        color: primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(title,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_isB) ...[
                      _buildCrossdockHeader(primary),
                      const SizedBox(height: 16),
                    ],
                    Text(
                        _isB
                            ? 'Cantidad por línea'
                            : 'Slot y cantidad por línea',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                    const SizedBox(height: 6),
                    ..._rows.map((r) => _buildRow(r, primary)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _obsController,
                      maxLines: 2,
                      decoration: _dec('Observaciones (opcional)'),
                    ),
                    if (_isB) ...[
                      const SizedBox(height: 16),
                      _buildPrintBlock(primary),
                    ],
                    if (_generalError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_generalError!,
                            style: TextStyle(
                                fontSize: 12.5, color: Colors.red.shade700)),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: ElevatedButton.icon(
                  onPressed: _submitDisabled ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Icon(_isB ? Icons.local_shipping_outlined : Icons.save,
                          size: 18),
                  label: Text(_isB ? 'Crear traslado' : 'Guardar todo'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    minimumSize: const Size(double.infinity, 46),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
