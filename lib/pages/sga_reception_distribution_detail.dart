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
///
/// SPEC-078: en modo distribuir hay un conmutador "Este almacén" (punto A,
/// el flujo de siempre) / "Otro almacén" (punto B): envía la cantidad a otro
/// almacén por cross docking desde la zona común. La sección "Otros
/// almacenes" propone los almacenes donde falta el artículo y avisa de los
/// traslados vencidos sin confirmar.
///
/// Ampliación SPEC-078 (igual que la pestaña Cross Docking): el albarán con
/// el QR se imprime ANTES de crear el envío (`labels/qr/render`, tipo
/// `crossdocking_order`, que reserva el `group_uuid`) y hay que confirmar
/// que se ha entregado al transportista. Si cambia un dato impreso se
/// reimprime con el mismo `group_uuid`.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_qr_label_printer.dart';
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

  /// Motivo de la sugerencia mientras [_selectedSlot] sea la sugerencia del
  /// backend y no una elección manual: `'preferred_main'`, `'preferred'` o
  /// `'same_article'`. Vacío si no es sugerido.
  String _suggestedReason = '';

  /// Ubicaciones preferentes del artículo (principal primero), ya filtradas
  /// por almacén y centro de coste. Se pasan al picker.
  List<Map<String, dynamic>> _preferredSlots = [];
  num _qty = 0;
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _obsController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _loadingSubmit = false;

  // ── SPEC-078: punto B (envío a otro almacén por cross docking) ──
  /// `false` = "Este almacén" (punto A); `true` = "Otro almacén" (punto B).
  bool _modeB = false;

  /// Respuesta normalizada de `other-warehouses` (needs/attended/others).
  Map<String, List<Map<String, dynamic>>> _other = const {
    'needs': [],
    'attended': [],
    'others': [],
  };
  bool _loadingOther = false;

  /// Todos los almacenes (`warehouses/list`); se cargan al entrar en B.
  List _warehouses = [];
  bool _loadingWarehouses = false;
  bool _warehousesLoaded = false;
  String? _destWarehouseId;

  /// Slots de cross docking del almacén de la recepción.
  List _stagingSlots = [];
  bool _loadingStaging = false;
  bool _stagingLoaded = false;
  Map? _stagingSlot;

  final TextEditingController _plateController = TextEditingController();
  DateTime _departure = DateTime.now();

  /// Plazo para confirmar la llegada (días). Ampliación SPEC-078.
  final TextEditingController _confirmDaysController = TextEditingController(
      text: '${SgaReceptionDistributionLogic.defaultConfirmDays}');

  // ── Albarán con QR impreso ANTES de crear el envío (ampliación SPEC-078) ──
  /// `group_uuid` reservado por el backend en la primera impresión; las
  /// reimpresiones lo reutilizan y el envío se crea con él.
  String? _printGroupUuid;
  String? _printedAt;
  int? _printCopies;

  /// Datos impresos en el albarán. `null` = todavía no se ha impreso.
  Map<String, String>? _printedSnapshot;
  bool _qrConfirmed = false;
  bool _printing = false;

  @override
  void initState() {
    super.initState();
    _line = Map<String, dynamic>.from(widget.line);
    _qty = SgaReceptionDistributionLogic.pendingToDistribute(_line);
    _qtyController.text = _qty.toString();
    for (final c in [
      _qtyController,
      _plateController,
      _obsController,
      _confirmDaysController,
    ]) {
      c.addListener(_onPrintedFieldChanged);
    }
    _preferredSlots = SgaReceptionDistributionLogic.parsePreferredSlots(
        _line['preferred_slots']);
    if (!widget.isReturn &&
        !SgaReceptionDistributionLogic.isFullyDistributed(_line)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchSuggestedSlot();
        _fetchOtherWarehouses();
      });
    }
  }

  String get _stagingFetchPath =>
      'api/v1/sga/location/slots/dependency/crossdocking'
      '?warehouse_id=${SgaReceptionDistributionLogic.warehouseId(_line)}';

  /// Estado del artículo en los demás almacenes (SPEC-078).
  Future<void> _fetchOtherWarehouses() async {
    setState(() => _loadingOther = true);
    dynamic res;
    try {
      res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/albaran/receptions/lines/${_line['id']}/other-warehouses',
        loader: false,
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _other = SgaReceptionDistributionLogic.parseOtherWarehouses(res);
      _loadingOther = false;
    });
  }

  /// Carga (una sola vez) lo que necesita el punto B: almacenes destino y
  /// slots de cross docking del almacén de la recepción.
  Future<void> _ensureModeBData() async {
    if (!_warehousesLoaded && !_loadingWarehouses) {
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
        if (mounted) {
          setState(() {
            _warehouses = data;
            _warehousesLoaded = true;
          });
        }
      } catch (_) {
      } finally {
        if (mounted) setState(() => _loadingWarehouses = false);
      }
    }
    if (!mounted) return;
    if (!_stagingLoaded && !_loadingStaging) {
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
            _stagingLoaded = true;
            // Preseleccionado si el almacén solo tiene uno.
            if (data.length == 1 && data.first is Map) {
              _stagingSlot ??= data.first as Map;
            }
          });
        }
      } catch (_) {
      } finally {
        if (mounted) setState(() => _loadingStaging = false);
      }
    }
  }

  /// Cambia entre punto A y punto B. En B la cantidad tiene que ser entera.
  void _setModeB(bool value, num pending) {
    setState(() => _modeB = value);
    if (value) {
      final maxInt = pending.floor();
      final current = _qty.floor();
      _setQty(current > maxInt ? maxInt : current, maxInt);
      _ensureModeBData();
    }
  }

  /// Botón "Enviar aquí" de un almacén de `needs`: pasa a punto B con ese
  /// almacén y la cantidad sugerida limitada a lo pendiente.
  void _sendHere(Map<String, dynamic> item, num pending) {
    final whId = (item['warehouse'] as Map)['id']?.toString();
    final suggested =
        SgaReceptionDistributionLogic.suggestedCrossdockQty(item, pending);
    final maxInt = pending.floor();
    setState(() {
      _modeB = true;
      _destWarehouseId = whId;
    });
    _setQty(suggested >= 1 ? suggested : (maxInt >= 1 ? 1 : 0), maxInt);
    _onPrintedFieldChanged();
    _ensureModeBData();
  }

  Future<void> _pickStagingSlot() async {
    final picked = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: SgaReceptionDistributionLogic.warehouseId(_line),
        fetchingSlots: _stagingFetchPath,
      ),
    );
    if (picked != null) setState(() => _stagingSlot = picked);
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

  String _warehouseName(String? id) {
    if (id == null) return '';
    for (final w in _warehouses) {
      if (w is Map && w['id']?.toString() == id) {
        return w['name']?.toString() ?? '';
      }
    }
    for (final group in _other.values) {
      for (final item in group) {
        final wh = item['warehouse'];
        if (wh is Map && wh['id']?.toString() == id) {
          return wh['name']?.toString() ?? '';
        }
      }
    }
    return '';
  }

  /// Datos que salen impresos en el albarán, con los valores actuales.
  Map<String, String> _currentPrintSnapshot() =>
      SgaReceptionDistributionLogic.crossdockPrintSnapshot(
        warehouseToId: _destWarehouseId,
        quantity: _qtyController.text,
        datetime: SgaReceptionDistributionLogic.formatDateTime(_departure),
        confirmDays: _confirmDaysController.text,
        vehiclePlate: _plateController.text,
        observations: _obsController.text,
      );

  /// `true` si ya se imprimió y después ha cambiado algún dato impreso.
  bool get _printedDataChanged =>
      SgaReceptionDistributionLogic.crossdockSnapshotChanged(
          _printedSnapshot, _currentPrintSnapshot());

  /// Si cambia un dato impreso, la confirmación de entrega deja de valer:
  /// se desmarca y hay que reimprimir (con el mismo `group_uuid`).
  void _onPrintedFieldChanged() {
    if (!mounted || _printedSnapshot == null) return;
    if (_qrConfirmed && _printedDataChanged) {
      setState(() => _qrConfirmed = false);
    } else {
      // Repinta el aviso "Reimprime el albarán" (aparece o desaparece).
      setState(() {});
    }
  }

  /// Campos del punto B válidos para imprimir el albarán.
  bool _canPrintCrossdock(num pending) =>
      _destWarehouseId != null &&
      _stagingSlot != null &&
      SgaReceptionDistributionLogic.validateCrossdockQuantity(
              _qtyController.text, pending) ==
          null &&
      SgaReceptionDistributionLogic.validateConfirmDays(
              _confirmDaysController.text) ==
          null;

  /// "Imprimir albarán": `POST labels/qr/render` (`crossdocking_order`)
  /// ANTES de crear el envío. La primera vez el backend reserva el
  /// `group_uuid`; las reimpresiones lo reutilizan.
  Future<void> _printCrossdockOrder() async {
    if (_formKey.currentState?.validate() != true) return;
    final destName = _warehouseName(_destWarehouseId);
    final copies = await SgaQrCopiesDialog.show(context,
        desc: 'Albarán de cross docking'
            '${destName.isEmpty ? '' : ' a $destName'}');
    if (!mounted || copies == null) return;

    final snapshot = _currentPrintSnapshot();
    final payload = SgaReceptionDistributionLogic.buildCrossdockRenderPayload(
      warehouseToId: _destWarehouseId,
      receptionLineId: _line['id'],
      quantity: int.tryParse(_qtyController.text.trim()) ?? 0,
      datetime: SgaReceptionDistributionLogic.formatDateTime(_departure),
      confirmDays: int.tryParse(_confirmDaysController.text.trim()) ??
          SgaReceptionDistributionLogic.defaultConfirmDays,
      vehiclePlate: _plateController.text,
      observations: _obsController.text,
      groupUuid: _printGroupUuid,
    );

    setState(() => _printing = true);
    try {
      final result = await printSgaQrLabelPayload(
        context: context,
        type: SgaQrLabelType.crossdockingOrder,
        payload: payload,
        copies: copies,
      );
      if (!mounted || result == null) return;
      final uuid = result.groupUuid;
      setState(() {
        // El uuid queda reservado aunque se cancele el diálogo de impresión,
        // para que la siguiente impresión lo reutilice.
        if (uuid.isNotEmpty) _printGroupUuid = uuid;
        if (result.printed && uuid.isNotEmpty) {
          _printedAt = SgaReceptionDistributionLogic.formatDateTime(
              DateTime.now());
          _printCopies = copies;
          _printedSnapshot = snapshot;
          _qrConfirmed = false;
        }
      });
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  /// Punto B: `POST lines/{id}/crossdock` con el `group_uuid` del albarán
  /// ya impreso y la confirmación de entrega del QR al transportista.
  Future<void> _submitCrossdock() async {
    if (_formKey.currentState?.validate() != true) return;
    if (_destWarehouseId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Seleccione el almacén destino'));
      return;
    }
    if (_stagingSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('Seleccione el slot de cross docking'));
      return;
    }
    if (_printGroupUuid == null ||
        _printedSnapshot == null ||
        _printedDataChanged) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          'Imprime el albarán con el QR antes de enviar'));
      return;
    }
    if (!_qrConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          'Confirma que has impreso y entregado el QR al transportista'));
      return;
    }
    final qty = int.tryParse(_qtyController.text.trim()) ?? 0;
    final destName = _warehouseName(_destWarehouseId);

    setState(() => _loadingSubmit = true);
    try {
      final payload = SgaReceptionDistributionLogic.buildCrossdockPayload(
        warehouseToId: _destWarehouseId,
        stagingSlotId: _stagingSlot!['id'],
        quantity: qty,
        datetime: SgaReceptionDistributionLogic.formatDateTime(_departure),
        groupUuid: _printGroupUuid!,
        confirmDays: int.tryParse(_confirmDaysController.text.trim()) ??
            SgaReceptionDistributionLogic.defaultConfirmDays,
        vehiclePlate: _plateController.text,
        observations: _obsController.text,
        printedAt: _printedAt,
        printCopies: _printCopies,
      );
      final response = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/albaran/receptions/lines/${_line['id']}/crossdock',
        jsonData: FormData.fromMap(payload),
      );
      if (!mounted || response == null) return;
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
          'Enviado a ${destName.isEmpty ? 'otro almacén' : destName}'
          ' por cross docking'));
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

  /// Preselecciona como destino la ubicación preferente del artículo (o, si
  /// no tiene, el último slot al que se distribuyó). Sin sugerencia usa la
  /// primera preferente que trae la línea; si tampoco hay, el operario elige
  /// el slot a mano como siempre.
  Future<void> _fetchSuggestedSlot() async {
    dynamic res;
    try {
      res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/albaran/receptions/lines/${_line['id']}/suggested-slot',
        loader: false,
      );
    } catch (_) {}
    if (!mounted) return;
    Map<String, dynamic>? slot =
        SgaReceptionDistributionLogic.parseSuggestedSlot(res);
    String reason = SgaReceptionDistributionLogic.parseSuggestedReason(res);
    final preferred =
        SgaReceptionDistributionLogic.parseSuggestedPreferredSlots(res);
    if (slot == null && _preferredSlots.isNotEmpty) {
      // Respaldo: preferentes que ya trae la línea.
      slot = _preferredSlots.first;
      reason = SgaReceptionDistributionLogic.isMainPreferred(slot)
          ? 'preferred_main'
          : 'preferred';
    }
    setState(() {
      if (preferred.isNotEmpty) _preferredSlots = preferred;
      // No pisar un slot que el operario ya haya elegido mientras cargaba.
      if (slot != null && _selectedSlot == null) {
        _selectedSlot = slot;
        _suggestedReason = reason.isEmpty ? 'same_article' : reason;
      }
    });
  }

  /// Texto de ayuda bajo el slot sugerido según el motivo.
  String get _suggestedHint {
    switch (_suggestedReason) {
      case 'preferred_main':
        return 'Ubicación preferente principal';
      case 'preferred':
        return 'Ubicación preferente (la principal no es válida para este almacén/centro de coste)';
      default:
        return 'Sugerido: último slot usado para este artículo';
    }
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
    _plateController.dispose();
    _confirmDaysController.dispose();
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
    // Siempre se envía cost_center (aunque vaya vacío): una línea sin centro
    // de coste solo puede ir a slots sin centro de coste.
    if (!widget.isReturn) {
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
        preferredSlots: widget.isReturn ? const [] : _preferredSlots,
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedSlot = picked;
        _suggestedReason = '';
      });
    }
  }

  Future<void> _submit() async {
    if (_modeB && !widget.isReturn) return _submitCrossdock();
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

  /// Sección "Otros almacenes" (SPEC-078): almacenes en alerta sin atender
  /// (`needs`) con botón "Enviar aquí" y, plegados, los ya atendidos.
  Widget _buildOtherWarehouses(num pending) {
    final needs = _other['needs'] ?? const [];
    final attended = _other['attended'] ?? const [];
    final grey = TextStyle(fontSize: 12, color: Colors.grey.shade600);

    Widget body;
    if (_loadingOther) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
    } else if (needs.isEmpty && attended.isEmpty) {
      body = Text('Ningún otro almacén necesita este artículo',
          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500));
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (needs.isEmpty)
            Text('Ningún otro almacén necesita este artículo',
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500)),
          ...needs.map((item) => _buildNeedTile(item, pending)),
          if (attended.isNotEmpty) _buildAttendedTile(attended),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Otros almacenes', style: grey),
        const SizedBox(height: 8),
        body,
      ],
    );
  }

  Widget _buildNeedTile(Map<String, dynamic> item, num pending) {
    final wh = item['warehouse'] as Map;
    final name = wh['name']?.toString() ?? '';
    final current = num.tryParse(item['current_stock']?.toString() ?? '') ?? 0;
    final min = SgaReceptionDistributionLogic.threshold(item, 'min');
    final reorder = SgaReceptionDistributionLogic.threshold(item, 'reorder');
    final belowMin = SgaReceptionDistributionLogic.isFlag(item['stock_min']);
    final atReorder =
        SgaReceptionDistributionLogic.isFlag(item['punto_de_pedido']);
    final suggested =
        SgaReceptionDistributionLogic.suggestedCrossdockQty(item, pending);
    final preferred = item['preferred_slot'];
    final preferredCode =
        preferred is Map ? (preferred['code']?.toString() ?? '') : '';
    final preferredMain = preferred is Map &&
        SgaReceptionDistributionLogic.isMainPreferred(preferred);
    final canSend = pending.floor() >= 1;
    // Traslados vencidos sin confirmar: el almacén vuelve a proponerse y se
    // puede enviar más, pero se avisa (ampliación SPEC-078).
    final overdue = SgaReceptionDistributionLogic.overdueWarning(item);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (belowMin)
                      _StatusChip(
                        text: 'Bajo mínimo $current/${min ?? '-'}',
                        color: Colors.red.shade700,
                      )
                    else if (atReorder)
                      _StatusChip(
                        text: 'Punto de pedido $current/${reorder ?? '-'}',
                        color: Colors.orange.shade800,
                      ),
                    if (suggested > 0)
                      _InfoChip(label: 'Sugerido', value: '$suggested'),
                    if (preferredCode.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(preferredMain ? Icons.star : Icons.star_border,
                              size: 13, color: Colors.amber.shade700),
                          const SizedBox(width: 2),
                          Text(preferredCode,
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ],
                      ),
                  ],
                ),
                if (overdue.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.schedule,
                            size: 14, color: Colors.orange.shade800),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(overdue,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade800)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: canSend && !_loadingSubmit
                ? () => _sendHere(item, pending)
                : null,
            child: const Text('Enviar aquí'),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendedTile(List<Map<String, dynamic>> attended) {
    final n = attended.length;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        dense: true,
        title: Text(
            n == 1
                ? '1 almacén ya atendido — en camino'
                : '$n almacenes ya atendidos — en camino',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
        children: attended.map((item) {
          final wh = item['warehouse'] as Map;
          return ListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 8),
            leading: Icon(Icons.local_shipping_outlined,
                size: 18, color: Colors.grey.shade600),
            title: Text(wh['name']?.toString() ?? '',
                style: const TextStyle(fontSize: 12.5)),
            trailing: _InfoChip(
                label: 'En camino',
                value: item['in_transit']?.toString() ?? '0'),
          );
        }).toList(),
      ),
    );
  }

  /// Campos del punto B: almacén destino, slot de cross docking del almacén
  /// de la recepción, matrícula y fecha/hora de salida.
  Widget _buildModeBFields(Color primary) {
    final label = TextStyle(fontSize: 12, color: Colors.grey.shade600);
    final destinations =
        SgaReceptionDistributionLogic.orderDestinationWarehouses(
      warehouses: _warehouses,
      needs: _other['needs'] ?? const [],
      excludeWarehouseId: SgaReceptionDistributionLogic.warehouseId(_line),
    );
    final needIds = (_other['needs'] ?? const [])
        .map((n) => (n['warehouse'] as Map)['id']?.toString())
        .toSet();
    final destValue =
        destinations.any((w) => w['id'].toString() == _destWarehouseId)
            ? _destWarehouseId
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Almacén destino', style: label),
        const SizedBox(height: 8),
        if (_loadingWarehouses && destinations.isEmpty)
          const LinearProgressIndicator(minHeight: 2)
        else
          DropdownButtonFormField<String>(
            value: destValue,
            isExpanded: true,
            hint: const Text('Elegir almacén destino'),
            decoration: InputDecoration(
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            items: destinations.map((w) {
              final id = w['id'].toString();
              final needs = needIds.contains(id);
              return DropdownMenuItem<String>(
                value: id,
                child: Row(
                  children: [
                    if (needs) ...[
                      Icon(Icons.warning_amber_rounded,
                          size: 16, color: Colors.orange.shade800),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(w['name']?.toString() ?? '',
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (v) {
              setState(() => _destWarehouseId = v);
              _onPrintedFieldChanged();
            },
            validator: (v) =>
                v == null ? 'Seleccione el almacén destino' : null,
          ),
        const SizedBox(height: 16),
        Text('Slot de cross docking', style: label),
        const SizedBox(height: 8),
        if (_loadingStaging && !_stagingLoaded)
          const LinearProgressIndicator(minHeight: 2)
        else if (_stagingLoaded && _stagingSlots.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              border: Border.all(color: Colors.orange.shade200),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Colors.orange.shade800, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Este almacén no tiene zona de cross docking',
                      style: TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: _pickStagingSlot,
            icon: const Icon(Icons.place_outlined, size: 18),
            label: Text(_stagingSlot == null
                ? 'Elegir slot de cross docking'
                : (_stagingSlot!['denominacion']?.toString().isNotEmpty == true
                    ? '${_stagingSlot!['code']} · ${_stagingSlot!['denominacion']}'
                    : '${_stagingSlot!['code']}')),
            style: OutlinedButton.styleFrom(
              foregroundColor: primary,
              side: BorderSide(color: primary.withOpacity(0.4)),
              minimumSize: const Size(double.infinity, 44),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _plateController,
          textCapitalization: TextCapitalization.characters,
          maxLength: 50,
          decoration: InputDecoration(
            labelText: 'Matrícula del vehículo (opcional)',
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: _pickDeparture,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'Fecha y hora de salida',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
              suffixIcon: const Icon(Icons.event, size: 18),
            ),
            child:
                Text(SgaReceptionDistributionLogic.formatDateTime(_departure)),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _confirmDaysController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Plazo para confirmar llegada (días)',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            isDense: true,
          ),
          validator: SgaReceptionDistributionLogic.validateConfirmDays,
        ),
      ],
    );
  }

  /// Bloque del albarán del punto B (como la pestaña Cross Docking): botón
  /// "Imprimir albarán" y casilla de confirmación de entrega del QR, que
  /// solo se activa después de imprimir y se desmarca si cambia algún dato
  /// impreso.
  Widget _buildCrossdockPrint(Color primary, num pending) {
    final printed = _printedSnapshot != null;
    final changed = _printedDataChanged;
    final canPrint = _canPrintCrossdock(pending) && !_printing;

    return Container(
      width: double.infinity,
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
                  : 'Imprime el albarán antes de enviar',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: canPrint ? _printCrossdockOrder : null,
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
          if (printed && changed)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                border: Border.all(color: Colors.orange.shade200),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Colors.orange.shade800, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Reimprime el albarán: has cambiado datos',
                        style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Confirmo que he impreso y entregado el QR al transportista',
              style: TextStyle(fontSize: 13),
            ),
            value: _qrConfirmed,
            onChanged: printed && !changed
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
    final isReturn = widget.isReturn;
    final primary =
        isReturn ? Colors.red.shade700 : Theme.of(context).colorScheme.primary;
    final pending = SgaReceptionDistributionLogic.pendingToDistribute(_line);
    final done = pending <= 0;
    final crossdocked =
        SgaReceptionDistributionLogic.crossdockedQuantity(_line);
    // Punto B solo en modo distribuir; ahí la cantidad tiene que ser entera.
    final modeB = _modeB && !isReturn;
    final num maxQty = modeB ? pending.floor() : pending;
    final noStagingSlot = modeB && _stagingLoaded && _stagingSlots.isEmpty;
    // Ampliación SPEC-078: solo se envía con el albarán impreso (sin cambios
    // posteriores) y la entrega del QR confirmada.
    final crossdockReady = _printGroupUuid != null &&
        _printedSnapshot != null &&
        !_printedDataChanged &&
        _qrConfirmed &&
        !_printing;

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
                          if (crossdocked > 0)
                            _InfoChip(
                                label: 'Enviada a otros almacenes',
                                value: '$crossdocked'),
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
                if (!isReturn && !done) ...[
                  _buildOtherWarehouses(pending),
                  const SizedBox(height: 16),
                ],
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
                  if (!isReturn) ...[
                    Text('Destino',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('Este almacén'),
                            icon: Icon(Icons.warehouse_outlined, size: 18),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text('Otro almacén'),
                            icon: Icon(Icons.local_shipping_outlined, size: 18),
                          ),
                        ],
                        selected: {_modeB},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) => _setModeB(s.first, pending),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (modeB)
                    _buildModeBFields(primary)
                  else ...[
                    Text(isReturn ? 'Slot de devoluciones' : 'Slot destino',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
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
                    if (_suggestedReason.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            _suggestedReason == 'same_article'
                                ? Icon(Icons.history,
                                    size: 13, color: Colors.grey.shade500)
                                : Icon(
                                    _suggestedReason == 'preferred_main'
                                        ? Icons.star
                                        : Icons.star_border,
                                    size: 13,
                                    color: Colors.amber.shade700),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(_suggestedHint,
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500)),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                      isReturn
                          ? 'Cantidad a devolver'
                          : (modeB
                              ? 'Cantidad a enviar (unidades enteras)'
                              : 'Cantidad a distribuir'),
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      GestureDetector(
                        onTap:
                            _qty > 0 ? () => _setQty(_qty - 1, maxQty) : null,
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
                            if (n > maxQty) {
                              _setQty(maxQty, maxQty);
                            } else {
                              setState(() => _qty = n < 0 ? 0 : n);
                            }
                          },
                          validator: (v) => modeB
                              ? SgaReceptionDistributionLogic
                                  .validateCrossdockQuantity(v, pending)
                              : SgaReceptionDistributionLogic.validateQuantity(
                                  v, pending),
                        ),
                      ),
                      GestureDetector(
                        onTap: _qty < maxQty
                            ? () => _setQty(_qty + 1, maxQty)
                            : null,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _qty < maxQty
                                ? primary.withOpacity(0.08)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: _qty < maxQty
                                    ? primary.withOpacity(0.3)
                                    : Colors.grey.shade200),
                          ),
                          child: Icon(Icons.add,
                              size: 20,
                              color: _qty < maxQty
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
                  if (modeB) ...[
                    _buildCrossdockPrint(primary, pending),
                    const SizedBox(height: 16),
                  ],
                  ElevatedButton(
                    onPressed: (_loadingSubmit ||
                            noStagingSlot ||
                            (modeB && !crossdockReady))
                        ? null
                        : _submit,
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
                        : Text(isReturn
                            ? 'Devolver a proveedor'
                            : (modeB ? 'Enviar a otro almacén' : 'Distribuir')),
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

/// Chip de estado de stock (rojo "Bajo mínimo", naranja "Punto de pedido").
class _StatusChip extends StatelessWidget {
  final String text;
  final Color color;

  const _StatusChip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        border: Border.all(color: color.withOpacity(0.4)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }
}
