import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/pages/sga_direct_consumption_logic.dart';
import 'package:flutter_application_1/pages/sga_location_success.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';
import 'package:flutter_application_1/services/sga_min_stock_inventory.dart';
import 'package:flutter_application_1/services/sga_location_inventory.dart';

/// Consumo inmediato de artículos y kits (SGA).
///
/// El operario elige almacén, imputación (orden de trabajo SAP o centro de
/// coste) y líneas; al confirmar se descuenta el stock en una sola llamada
/// (`direct-consumption`). No hay ciclo pendiente → picking → completada.
///
/// Se embebe dentro de [SgaLocationUnifiedForm], que ya aporta el scaffold con
/// scroll: aquí no se usan `Expanded` ni listas con scroll propio. Los
/// catálogos largos (OT, CECO, artículos) se eligen en hojas inferiores.
class SgaDirectConsumptionForm extends StatefulWidget {
  /// Almacenes en los que el usuario tiene permiso de consumo
  /// (`direct_consumption_warehouse_ids`). El selector solo muestra estos.
  final Set<int> allowedWarehouseIds;

  const SgaDirectConsumptionForm({
    super.key,
    required this.allowedWarehouseIds,
  });

  @override
  State<SgaDirectConsumptionForm> createState() =>
      _SgaDirectConsumptionFormState();
}

class _SgaDirectConsumptionFormState extends State<SgaDirectConsumptionForm> {
  int _currentStep = 0;

  List<dynamic> _warehouses = [];
  bool _loadingWarehouses = false;
  dynamic _warehouseId;

  SgaImputationType _imputationType = SgaImputationType.order;
  Map? _selectedOrder;
  Map? _selectedCeco;

  final List<SgaConsumptionLine> _lines = [];
  final Map<String, TextEditingController> _qtyControllers = {};
  final TextEditingController _observationsController = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchWarehouses());
  }

  @override
  void dispose() {
    _observationsController.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _clearLines() {
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    _qtyControllers.clear();
    _lines.clear();
  }

  void _resetFlow() {
    _observationsController.clear();
    setState(() {
      _currentStep = 0;
      _warehouseId = sgaDefaultWarehouseId(_warehouses);
      _imputationType = SgaImputationType.order;
      _selectedOrder = null;
      _selectedCeco = null;
      _clearLines();
    });
  }

  Future<void> _fetchWarehouses() async {
    setState(() => _loadingWarehouses = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list?available=1',
        loader: false,
      );
      if (mounted) {
        final allowed = SgaDirectConsumptionLogic.filterAllowedWarehouses(
          SgaDirectConsumptionLogic.dataList(res),
          widget.allowedWarehouseIds,
        );
        setState(() {
          _warehouses = allowed;
          // Por defecto el primero de los permitidos.
          _warehouseId = sgaDefaultWarehouseId(allowed, _warehouseId);
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingWarehouses = false);
    }
  }

  // ── Estado derivado ────────────────────────────────────────────────────────

  String? get _sapOrderAufnr => _imputationType == SgaImputationType.order
      ? (_selectedOrder?['aufnr'])?.toString()
      : null;

  String? get _costCenter =>
      _imputationType == SgaImputationType.costCenter && _selectedCeco != null
          ? SgaDirectConsumptionLogic.cecoCode(_selectedCeco!)
          : null;

  String get _imputationLabel {
    if (_imputationType == SgaImputationType.order && _selectedOrder != null) {
      return 'OT ${SgaDirectConsumptionLogic.orderLabel(_selectedOrder!)}';
    }
    if (_imputationType == SgaImputationType.costCenter &&
        _selectedCeco != null) {
      return 'CECO ${SgaDirectConsumptionLogic.cecoLabel(_selectedCeco!)}';
    }
    return '';
  }

  String _warehouseName(dynamic id) {
    final w = _warehouses.cast<Map?>().firstWhere(
          (e) => e?['id'] == id,
          orElse: () => null,
        );
    return w?['name']?.toString() ?? '';
  }

  num get _totalUnits => _lines.fold<num>(0, (s, l) => s + l.quantity);

  bool get _canSubmit => SgaDirectConsumptionLogic.canSubmit(
        warehouseId: _warehouseId,
        sapOrderAufnr: _sapOrderAufnr,
        costCenter: _costCenter,
        lines: _lines,
      );

  bool _canStepContinue() {
    switch (_currentStep) {
      case 0:
        return _warehouseId != null;
      case 1:
        return (_sapOrderAufnr ?? _costCenter ?? '').isNotEmpty;
      case 2:
        return _canSubmit;
    }
    return false;
  }

  // ── Acciones ───────────────────────────────────────────────────────────────

  void _setImputationType(SgaImputationType type) {
    if (type == _imputationType) return;
    // Excluyentes: al cambiar de tipo se limpia la otra selección.
    setState(() {
      _imputationType = type;
      _selectedOrder = null;
      _selectedCeco = null;
    });
  }

  Future<void> _pickImputation() async {
    final isOrder = _imputationType == SgaImputationType.order;
    final picked = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _ImputationPickerSheet(
        type: _imputationType,
        selected: isOrder ? _selectedOrder : _selectedCeco,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isOrder) {
        _selectedOrder = picked;
      } else {
        _selectedCeco = picked;
      }
    });
  }

  Future<void> _addLine() async {
    final line = await showModalBottomSheet<SgaConsumptionLine>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _AddConsumptionLineSheet(
        warehouseId: _warehouseId,
        existingLines: List.unmodifiable(_lines),
      ),
    );
    if (line == null || !mounted) return;
    setState(() => _lines.add(line));
  }

  void _removeLine(SgaConsumptionLine line) {
    setState(() {
      _lines.remove(line);
      _qtyControllers.remove(line.stockKey)?.dispose();
    });
  }

  void _setLineQuantity(SgaConsumptionLine line, num qty,
      {bool syncText = true}) {
    setState(() => line.quantity = qty);
    if (syncText) {
      final ctrl = _qtyControllers[line.stockKey];
      if (ctrl != null) ctrl.text = _formatQty(qty);
    }
  }

  Future<void> _onStepContinue() async {
    if (_currentStep < 2) {
      setState(() => _currentStep++);
      return;
    }
    await _submit();
  }

  /// Inventario forzado por stock mínimo, igual que en picking y crossdocking.
  /// No bloquea el consumo: si falla la consulta, se sigue sin él.
  Future<void> _promptMinStockInventory() async {
    setState(() => _submitting = true);
    Set<dynamic> due = {};
    try {
      due =
          await SgaMinStockInventory.fetchDueArticleIds(context, _warehouseId);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted) return;
    await SgaMinStockInventory.promptIfNeeded(
      context,
      entries: [
        for (final l in _lines)
          if (!l.isKit)
            SgaMinStockEntry(
              articleId: l.itemId,
              name: l.itemName,
              code: l.itemCode,
              minStock: l.minStock,
              slotId: l.slotId,
              slotCode: l.slotCode,
              stockQty: l.available.toDouble(),
              selectedQty: l.quantity.toDouble(),
            ),
      ],
      dueArticleIds: due,
      warehouseId: _warehouseId,
    );
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    await _promptMinStockInventory();
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ConfirmConsumptionDialog(
        details: [
          MapEntry('Almacén', _warehouseName(_warehouseId)),
          MapEntry('Imputación', _imputationLabel),
          MapEntry('Líneas', '${_lines.length}'),
          MapEntry('Unidades', _formatQty(_totalUnits)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    final payload = SgaDirectConsumptionLogic.buildPayload(
      warehouseId: _warehouseId,
      imputationType: _imputationType,
      sapOrderAufnr: _sapOrderAufnr,
      costCenter: _costCenter,
      observations: _observationsController.text,
      lines: _lines,
    );
    try {
      final Response? res = await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/internal/orders/direct-consumption',
        jsonData: payload,
      );
      if (res == null || !mounted) return;
      final body = SgaDirectConsumptionLogic.decodeErrorBody(res.data);
      final result = SgaDirectConsumptionLogic.parseSuccess(body);
      setState(() => _submitting = false);
      await _showResult(result);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final body = SgaDirectConsumptionLogic.decodeErrorBody(e.response?.data);
      final message = body != null
          ? SgaDirectConsumptionLogic.parseErrors(body['errors'])
          : (e.message ?? 'Error desconocido');
      await _showErrorDialog(
        message,
        SgaDirectConsumptionLogic.parseFailedLines(body?['failed_lines']),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showResult(SgaConsumptionResult result) async {
    if (result.partial) {
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          icon: Icon(Icons.warning_amber_rounded,
              color: Colors.orange.shade700, size: 40),
          title: const Text('Consumo parcial'),
          content: _FailedLinesContent(
            message: 'SAP rechazó algunas líneas. Lo aceptado quedó consumido; '
                'lo rechazado vuelve a su slot y queda pendiente en el '
                'backoffice.',
            failedLines: result.failedLines,
          ),
          actions: [
            if (SgaLocationInventory.canOffer(_warehouseId, result.failedLines))
              _inventoryAction(ctx),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Entendido'),
            ),
          ],
        ),
      ).then((wants) =>
          wants == true ? _openLocationInventory(result.failedLines) : null);
      if (!mounted) return;
    }

    final action = await SgaLocationSuccessPage.show(
      context,
      title:
          result.partial ? 'Consumo parcial registrado' : 'Consumo registrado',
      message: result.partial
          ? '${result.failedLines.length} línea(s) rechazada(s) por SAP '
              'quedan pendientes en el backoffice.'
          : 'El stock se ha descontado del almacén.',
      details: [
        MapEntry('Justificante', result.orderCode),
        MapEntry('Almacén', _warehouseName(_warehouseId)),
        MapEntry('Imputación', _imputationLabel),
        MapEntry('Líneas', '${_lines.length}'),
        MapEntry('Unidades', _formatQty(_totalUnits)),
      ],
      newOperationLabel: 'Nuevo consumo',
    );
    if (!mounted) return;
    if (action == SgaLocationSuccessAction.newOperation) {
      _resetFlow();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _showErrorDialog(
      String message, List<Map<String, dynamic>> failedLines) async {
    final wants = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        icon: Icon(Icons.error_outline, color: Colors.red.shade700, size: 40),
        title: const Text('No se consumió nada'),
        content:
            _FailedLinesContent(message: message, failedLines: failedLines),
        actions: [
          if (SgaLocationInventory.canOffer(_warehouseId, failedLines))
            _inventoryAction(ctx),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (wants == true) await _openLocationInventory(failedLines);
  }

  /// Botón del diálogo de rechazo SAP: cierra con `true` para abrir el
  /// inventario de las ubicaciones rechazadas.
  Widget _inventoryAction(BuildContext ctx) => TextButton.icon(
        onPressed: () => Navigator.pop(ctx, true),
        icon: const Icon(Icons.fact_check_outlined, size: 18),
        label: const Text('Crear inventario de la ubicación'),
      );

  /// Inventario de las ubicaciones rechazadas: lo que se declare distinto del
  /// sistema genera una solicitud de ajuste de stock.
  Future<void> _openLocationInventory(List<dynamic> failedLines) async {
    if (!mounted) return;
    await SgaLocationInventory.openForFailedLines(
      context,
      warehouseId: _warehouseId,
      failedLines: failedLines,
    );
  }

  // ── UI ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_loadingWarehouses || _submitting) const LinearProgressIndicator(),
        Stepper(
          currentStep: _currentStep,
          physics: const NeverScrollableScrollPhysics(),
          onStepContinue: _onStepContinue,
          onStepCancel: () {
            if (_currentStep > 0) setState(() => _currentStep--);
          },
          controlsBuilder: (ctx, details) {
            final isLast = _currentStep == 2;
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  ElevatedButton(
                    onPressed: _canStepContinue() && !_submitting
                        ? details.onStepContinue
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: _submitting && isLast
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isLast ? 'Consumir' : 'Siguiente'),
                  ),
                  if (_currentStep > 0) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _submitting ? null : details.onStepCancel,
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Anterior'),
                    ),
                  ],
                ],
              ),
            );
          },
          steps: [
            _buildWarehouseStep(primary),
            _buildImputationStep(primary),
            _buildLinesStep(primary),
          ],
        ),
      ],
    );
  }

  Step _buildWarehouseStep(Color primary) {
    final name = _warehouseName(_warehouseId);
    return Step(
      title: const Text('Almacén'),
      subtitle: _currentStep > 0 && name.isNotEmpty
          ? Text(name, style: TextStyle(fontSize: 11.5, color: primary))
          : null,
      isActive: _currentStep >= 0,
      state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      content: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectComponent(
              label: 'Seleccionar almacén',
              items: _warehouses
                  .map((w) => DropdownMenuItem(
                        value: w['id'],
                        child: Text(w['name']?.toString() ?? ''),
                      ))
                  .toList(),
              value: _warehouseId,
              onChanged: _warehouses.isEmpty
                  ? null
                  : (v) {
                      if (v == _warehouseId) return;
                      // Las líneas dependen del stock del almacén: al cambiarlo
                      // dejan de ser válidas.
                      setState(() {
                        _warehouseId = v;
                        _clearLines();
                      });
                    },
              validator: (v) => v == null ? 'Requerido' : null,
            ),
            if (!_loadingWarehouses && _warehouses.isEmpty)
              const SgaNoWarehouseNotice(),
          ],
        ),
      ),
    );
  }

  Step _buildImputationStep(Color primary) {
    final label = _imputationLabel;
    final isOrder = _imputationType == SgaImputationType.order;
    return Step(
      title: const Text('Imputación'),
      subtitle: _currentStep > 1 && label.isNotEmpty
          ? Text(label,
              style: TextStyle(fontSize: 11.5, color: primary),
              overflow: TextOverflow.ellipsis)
          : null,
      isActive: _currentStep >= 1,
      state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _ChoiceCard(
                  title: 'Orden trabajo',
                  subtitle: 'OT de SAP',
                  icon: Icons.build_outlined,
                  selected: isOrder,
                  primary: primary,
                  onTap: () => _setImputationType(SgaImputationType.order),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ChoiceCard(
                  title: 'Centro coste',
                  subtitle: 'CECO de SAP',
                  icon: Icons.account_balance_outlined,
                  selected: !isOrder,
                  primary: primary,
                  onTap: () => _setImputationType(SgaImputationType.costCenter),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          isOrder ? _buildOrderField(primary) : _buildCecoField(primary),
        ],
      ),
    );
  }

  Widget _buildOrderField(Color primary) {
    final order = _selectedOrder;
    if (order == null) {
      return _EmptyPickerField(
        icon: Icons.build_outlined,
        label: 'Seleccionar orden de trabajo',
        onTap: _pickImputation,
      );
    }
    return _SelectedImputationCard(
      primary: primary,
      code: order['aufnr']?.toString() ?? '',
      title: (order['ktext'] ?? '').toString().trim(),
      chips: [
        MapEntry('Tipo', (order['ilatx'] ?? order['auart'] ?? '').toString()),
        MapEntry('Equipo', (order['eqktx'] ?? '').toString()),
        MapEntry('Inicio', (order['gstrp'] ?? '').toString()),
      ],
      onTap: _pickImputation,
    );
  }

  Widget _buildCecoField(Color primary) {
    final ceco = _selectedCeco;
    if (ceco == null) {
      return _EmptyPickerField(
        icon: Icons.account_balance_outlined,
        label: 'Seleccionar centro de coste',
        onTap: _pickImputation,
      );
    }
    return _SelectedImputationCard(
      primary: primary,
      code: SgaDirectConsumptionLogic.cecoCode(ceco),
      title: (ceco['KTEXT'] ?? ceco['LTEXT'] ?? '').toString().trim(),
      chips: const [],
      onTap: _pickImputation,
    );
  }

  Step _buildLinesStep(Color primary) {
    return Step(
      title: const Text('Artículos a consumir'),
      isActive: _currentStep >= 2,
      state: StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_lines.isNotEmpty)
            _SummaryBadge(
              primary: primary,
              count: _lines.length,
              text: '${_lines.length} línea(s) · '
                  '${_formatQty(_totalUnits)} unidad(es)',
            ),
          if (_lines.isEmpty)
            const _EmptyLinesPlaceholder()
          else
            ..._lines.map((l) => _buildLineCard(l, primary)),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: _submitting ? null : _addLine,
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Añadir artículo o kit'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primary,
              side: BorderSide(color: primary.withOpacity(0.5)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _observationsController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Observaciones',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLineCard(SgaConsumptionLine line, Color primary) {
    final sku = SgaDirectConsumptionLogic.displaySku(line.itemCode);
    final exceeds = line.quantity > line.available;
    final ctrl = _qtyControllers.putIfAbsent(
      line.stockKey,
      () => TextEditingController(text: _formatQty(line.quantity)),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: exceeds ? Colors.red.shade300 : primary,
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: primary.withOpacity(0.08),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _TypeTag(isKit: line.isKit, primary: primary),
              if (sku.isNotEmpty) ...[
                const SizedBox(width: 6),
                _CodeChip(sku),
              ],
              const Spacer(),
              GestureDetector(
                onTap: _submitting ? null : () => _removeLine(line),
                child: CircleAvatar(
                  radius: 12,
                  backgroundColor: Colors.grey.shade100,
                  child: const Icon(Icons.close, size: 14, color: Colors.grey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(line.itemName,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            '${_formatQty(line.available)} disponibles',
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          _InfoBox(
            primary: primary,
            chips: [
              MapEntry('Slot', line.slotCode),
              if (line.isKit)
                MapEntry(
                    'Lote',
                    line.lotCostCenter.isEmpty
                        ? 'Sin CECO'
                        : line.lotCostCenter),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text('Cantidad',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              const Spacer(),
              _QtyControl(
                controller: ctrl,
                primary: primary,
                canDecrement: line.quantity > 1,
                canIncrement: line.quantity + 1 <= line.available,
                onDecrement: () => _setLineQuantity(line, line.quantity - 1),
                onIncrement: () => _setLineQuantity(line, line.quantity + 1),
                onChanged: (v) {
                  final n = _parseQty(v);
                  if (n == null) return;
                  if (n > line.available) {
                    _setLineQuantity(line, line.available);
                    ctrl.selection = TextSelection.fromPosition(
                        TextPosition(offset: ctrl.text.length));
                  } else {
                    _setLineQuantity(line, n, syncText: false);
                  }
                },
              ),
            ],
          ),
          if (line.quantity <= 0 || exceeds)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _WarningStrip(
                exceeds
                    ? 'Excede el stock disponible'
                    : 'Indica una cantidad mayor que 0',
              ),
            ),
        ],
      ),
    );
  }
}

String _formatQty(num n) =>
    n == n.roundToDouble() ? n.toInt().toString() : n.toString();

num? _parseQty(String v) => num.tryParse(v.trim().replaceAll(',', '.'));

// ─── Hoja para elegir OT o CECO ──────────────────────────────────────────────

/// Buscador de la imputación. Las OT se buscan en servidor (máx. 50); los
/// CECO se piden una vez a SAP, se cachean en la sesión y se filtran en local.
class _ImputationPickerSheet extends StatefulWidget {
  final SgaImputationType type;
  final Map? selected;

  const _ImputationPickerSheet({required this.type, this.selected});

  @override
  State<_ImputationPickerSheet> createState() => _ImputationPickerSheetState();
}

class _ImputationPickerSheetState extends State<_ImputationPickerSheet> {
  /// Los CECO se consultan a SAP en vivo y tardan: se cachean durante la
  /// sesión de la app.
  static List<dynamic>? _cecoCache;

  bool get _isOrder => widget.type == SgaImputationType.order;

  List<dynamic> _items = [];
  bool _loading = false;
  String? _error;
  String _query = '';
  Timer? _searchTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (!_isOrder && _cecoCache != null) {
      setState(() => _items = _cecoCache!);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = _query.trim();
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: _isOrder
            ? (q.isEmpty
                ? 'api/v1/sga/internal/orders/sap-ordenes'
                : 'api/v1/sga/internal/orders/sap-ordenes?search=${Uri.encodeQueryComponent(q)}')
            : 'api/v1/sga/stock-alert-statuses/sap/cost-centers',
        loader: false,
      );
      final data = SgaDirectConsumptionLogic.dataList(res);
      if (!_isOrder) _cecoCache = data;
      if (mounted) setState(() => _items = data);
    } catch (_) {
      if (mounted) {
        setState(() => _error = _isOrder
            ? 'No se pudieron cargar las órdenes de trabajo.'
            : 'SAP no responde. Puedes imputar el consumo a una orden de '
                'trabajo.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String v) {
    setState(() => _query = v);
    if (_isOrder) {
      _searchTimer?.cancel();
      _searchTimer = Timer(const Duration(milliseconds: 600), _fetch);
    }
  }

  bool _isSelected(Map item) {
    final sel = widget.selected;
    if (sel == null) return false;
    return _isOrder
        ? sel['aufnr'] == item['aufnr']
        : SgaDirectConsumptionLogic.cecoCode(sel) ==
            SgaDirectConsumptionLogic.cecoCode(item);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final items = _isOrder
        ? _items
        : SgaDirectConsumptionLogic.filterCecos(_items, _query);

    return _SheetFrame(
      title: _isOrder ? 'Orden de trabajo' : 'Centro de coste',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: _SearchField(
              hint: _isOrder
                  ? 'Nº de orden, descripción, equipo…'
                  : 'Código o descripción',
              onChanged: _onSearch,
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _ErrorState(message: _error!, onRetry: _fetch)
                    : items.isEmpty
                        ? _EmptyState(
                            icon: Icons.search_off,
                            text: _isOrder
                                ? 'Sin órdenes de trabajo'
                                : 'Sin centros de coste',
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            itemCount: items.length,
                            itemBuilder: (_, i) {
                              final item = items[i] as Map;
                              return _isOrder
                                  ? _orderTile(item, primary)
                                  : _cecoTile(item, primary);
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Widget _orderTile(Map order, Color primary) {
    final meta = [order['ilatx'], order['eqktx'], order['gstrp']]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .join(' · ');
    return _PickerTile(
      primary: primary,
      selected: _isSelected(order),
      code: order['aufnr']?.toString() ?? '',
      title: (order['ktext'] ?? '').toString().trim(),
      subtitle: meta,
      onTap: () => Navigator.pop(context, order),
    );
  }

  Widget _cecoTile(Map ceco, Color primary) {
    return _PickerTile(
      primary: primary,
      selected: _isSelected(ceco),
      code: SgaDirectConsumptionLogic.cecoCode(ceco),
      title: (ceco['KTEXT'] ?? ceco['LTEXT'] ?? '').toString().trim(),
      onTap: () => Navigator.pop(context, ceco),
    );
  }
}

// ─── Hoja para añadir una línea ──────────────────────────────────────────────

/// Cascada artículo/kit → slot/lote → cantidad. Devuelve la
/// [SgaConsumptionLine] montada, o `null` si se cierra sin añadir.
class _AddConsumptionLineSheet extends StatefulWidget {
  final dynamic warehouseId;
  final List<SgaConsumptionLine> existingLines;

  const _AddConsumptionLineSheet({
    required this.warehouseId,
    required this.existingLines,
  });

  @override
  State<_AddConsumptionLineSheet> createState() =>
      _AddConsumptionLineSheetState();
}

class _AddConsumptionLineSheetState extends State<_AddConsumptionLineSheet> {
  bool _isKit = false;
  List<dynamic> _items = [];
  bool _loadingItems = false;
  String _query = '';
  bool _resolvingScan = false;
  String? _scanError;

  Map? _selectedItem;
  List<dynamic> _slots = [];
  bool _loadingSlots = false;

  Map? _selectedSlot;
  final TextEditingController _qtyController = TextEditingController();
  String? _qtyError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchItems());
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  Future<void> _fetchItems() async {
    setState(() {
      _loadingItems = true;
      _items = [];
    });
    final endpoint = _isKit ? 'kits-with-stock' : 'articles-with-stock';
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/internal/orders/$endpoint?warehouse_id=${widget.warehouseId}',
        loader: false,
      );
      print(res);
      if (mounted) {
        setState(() => _items = SgaDirectConsumptionLogic.dataList(res));
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingItems = false);
    }
  }

  Future<void> _selectItem(Map item) async {
    setState(() {
      _selectedItem = item;
      _selectedSlot = null;
      _slots = [];
      _loadingSlots = true;
    });
    final url = _isKit
        ? 'api/v1/sga/internal/orders/slots-with-kit?kit_id=${item['id']}&warehouse_id=${widget.warehouseId}'
        : 'api/v1/sga/internal/orders/slots-with-article?article_id=${item['id']}&warehouse_id=${widget.warehouseId}';
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: url,
        loader: false,
      );
      if (mounted) {
        setState(() => _slots = SgaDirectConsumptionLogic.dataList(res));
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  /// Escanea la etiqueta QR (o el código) de un artículo/kit y salta
  /// directamente a elegir ubicación. Si el código no es de la etiqueta SGA
  /// (EAN, código de proveedor...), se resuelve con `search-by-code`.
  Future<void> _scanItem() async {
    final scanned = await showDialog<String>(
      context: context,
      builder: (_) => const SgaQrScanDialog(),
    );
    if (scanned == null || scanned.trim().isEmpty || !mounted) return;
    setState(() => _scanError = null);

    final local = SgaDirectConsumptionLogic.matchScannedItem(_items, scanned);
    if (local != null) {
      _selectItem(local);
      return;
    }
    if (_isKit) {
      setState(
          () => _scanError = 'No hay ningún kit con stock para este código');
      return;
    }

    setState(() => _resolvingScan = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/search-by-code?code=${Uri.encodeComponent(scanned.trim())}',
        loader: false,
      );
      if (!mounted) return;
      final found = SgaDirectConsumptionLogic.dataList(res).whereType<Map>();
      final ids = found
          .map((r) =>
              (r['article'] is Map ? r['article']['id'] : r['id'])?.toString())
          .whereType<String>()
          .toSet();
      final match = _items.whereType<Map>().cast<Map?>().firstWhere(
          (i) => ids.contains(i!['id']?.toString()),
          orElse: () => null);
      if (match != null) {
        _selectItem(match);
      } else {
        setState(() => _scanError = found.isEmpty
            ? 'Código no reconocido'
            : 'El artículo no tiene stock en este almacén');
      }
    } catch (_) {
      if (mounted) setState(() => _scanError = 'Código no reconocido');
    } finally {
      if (mounted) setState(() => _resolvingScan = false);
    }
  }

  String _itemName(Map item) =>
      (_isKit ? item['name'] : item['short_desc'])?.toString() ?? '';

  String _lotLabel(Map stock) {
    final cc = (stock['cost_center'] ?? '').toString().trim();
    return cc.isEmpty ? 'Sin CECO' : cc;
  }

  SgaConsumptionLine _buildLine(Map stock, num qty) {
    final slot = stock['slot'] as Map?;
    return SgaConsumptionLine(
      isKit: _isKit,
      itemId: _selectedItem!['id'] as int,
      itemName: _itemName(_selectedItem!),
      itemCode: _selectedItem!['sku_code']?.toString() ?? '',
      slotId: (stock['slot_id'] ?? slot?['id']) as int,
      slotCode: slot?['code']?.toString() ?? '',
      lotCostCenter:
          _isKit ? (stock['cost_center'] ?? '').toString().trim() : '',
      available: (stock['quantity'] as num?) ?? 0,
      minStock:
          _isKit ? null : num.tryParse('${_selectedItem!['min_stock'] ?? ''}'),
      quantity: qty,
    );
  }

  bool _slotAlreadyUsed(Map stock) => SgaDirectConsumptionLogic.isDuplicate(
      widget.existingLines, _buildLine(stock, 0));

  num get _available => (_selectedSlot?['quantity'] as num?) ?? 0;

  void _setQty(num qty) {
    setState(() {
      _qtyController.text = _formatQty(qty);
      _qtyError = null;
    });
  }

  void _confirm() {
    final qty = _parseQty(_qtyController.text) ?? 0;
    if (!SgaDirectConsumptionLogic.isValidQuantity(qty, _available)) {
      setState(() => _qtyError = qty <= 0
          ? 'Indica una cantidad mayor que 0'
          : 'Máximo disponible: ${_formatQty(_available)}');
      return;
    }
    Navigator.pop(context, _buildLine(_selectedSlot!, qty));
  }

  void _back() {
    setState(() {
      if (_selectedSlot != null) {
        _selectedSlot = null;
        _qtyError = null;
      } else {
        _selectedItem = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final String title;
    if (_selectedItem == null) {
      title = 'Añadir artículo o kit';
    } else if (_selectedSlot == null) {
      title = _isKit ? 'Elegir lote' : 'Elegir ubicación';
    } else {
      title = 'Cantidad a consumir';
    }
    final stage = _selectedItem == null ? 0 : (_selectedSlot == null ? 1 : 2);

    return _SheetFrame(
      title: title,
      onBack: _selectedItem != null ? _back : null,
      progress: stage,
      child: switch (stage) {
        0 => _buildItemList(primary),
        1 => _buildSlotList(primary),
        _ => _buildQuantity(primary),
      },
    );
  }

  Widget _buildItemList(Color primary) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _items
        : _items.where((i) {
            final m = i as Map;
            return _itemName(m).toLowerCase().contains(q) ||
                (m['sku_code'] ?? '').toString().contains(q);
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: _ChoiceCard(
                  title: 'Artículo',
                  subtitle: 'Stock suelto',
                  icon: Icons.inventory_2_outlined,
                  selected: !_isKit,
                  primary: primary,
                  onTap: () {
                    if (!_isKit) return;
                    setState(() => _isKit = false);
                    _fetchItems();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ChoiceCard(
                  title: 'Kit',
                  subtitle: 'Kits completos',
                  icon: Icons.widgets_outlined,
                  selected: _isKit,
                  primary: primary,
                  onTap: () {
                    if (_isKit) return;
                    setState(() => _isKit = true);
                    _fetchItems();
                  },
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _SearchField(
                  hint: _isKit ? 'Buscar kit' : 'Buscar artículo o código',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Escanear QR',
                onPressed: (_loadingItems || _resolvingScan) ? null : _scanItem,
                icon: _resolvingScan
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.qr_code_scanner),
              ),
            ],
          ),
        ),
        if (_scanError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(_scanError!,
                style: TextStyle(fontSize: 12, color: Colors.red.shade700)),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: _loadingItems
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? _EmptyState(
                      icon: Icons.inventory_2_outlined,
                      text: _isKit
                          ? 'No hay kits completos con stock'
                          : 'No hay artículos con stock',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final item = filtered[i] as Map;
                        final components = _isKit && item['items'] is List
                            ? '${(item['items'] as List).length} componente(s)'
                            : '';
                        return _PickerTile(
                          primary: primary,
                          code: SgaDirectConsumptionLogic.displaySku(
                              item['sku_code']?.toString()),
                          title: _itemName(item),
                          subtitle: components,
                          trailing: Icon(Icons.chevron_right,
                              color: Colors.grey.shade400),
                          onTap: () => _selectItem(item),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildSelectedItemHeader(Color primary) {
    final sku = SgaDirectConsumptionLogic.displaySku(
        _selectedItem!['sku_code']?.toString());
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.04),
        border: Border.all(color: primary.withOpacity(0.15)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          _TypeTag(isKit: _isKit, primary: primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (sku.isNotEmpty) _CodeChip(sku),
                Text(_itemName(_selectedItem!),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotList(Color primary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSelectedItemHeader(primary),
        Expanded(
          child: _loadingSlots
              ? const Center(child: CircularProgressIndicator())
              : _slots.isEmpty
                  ? const _EmptyState(
                      icon: Icons.location_off_outlined,
                      text: 'Sin stock disponible en ubicaciones',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: _slots.length,
                      itemBuilder: (_, i) {
                        final stock = _slots[i] as Map;
                        return _buildSlotTile(stock, primary);
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildSlotTile(Map stock, Color primary) {
    final slot = stock['slot'] as Map?;
    final qty = (stock['quantity'] as num?) ?? 0;
    final used = _slotAlreadyUsed(stock);
    String s(String k) => (slot?[k] ?? '').toString().trim();

    final chips = <MapEntry<String, String>>[
      if (_isKit) MapEntry('Lote', _lotLabel(stock)),
      MapEntry('Denominación', s('denominacion')),
      MapEntry('Nave', s('nave')),
      MapEntry('Pasillo', s('pasillo')),
      MapEntry('Altura', s('altura')),
      MapEntry('Profundidad', s('profundidad')),
    ].where((e) => e.value.isNotEmpty).toList();

    return Opacity(
      opacity: used ? 0.5 : 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: used
                ? null
                : () => setState(() {
                      _selectedSlot = stock;
                      _qtyController.text = '1';
                      _qtyError = null;
                    }),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.place_outlined, size: 18, color: primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(s('code'),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                      if (used)
                        const _Pill(text: 'Ya añadido')
                      else
                        _AvailablePill(qty: qty, primary: primary),
                    ],
                  ),
                  if (chips.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _InfoBox(primary: primary, chips: chips),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuantity(Color primary) {
    final slot = _selectedSlot!['slot'] as Map?;
    final current = _parseQty(_qtyController.text) ?? 0;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _buildSelectedItemHeader(primary),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _InfoBox(
            primary: primary,
            chips: [
              MapEntry('Slot', slot?['code']?.toString() ?? ''),
              if (_isKit) MapEntry('Lote', _lotLabel(_selectedSlot!)),
              MapEntry('Disponible', _formatQty(_available)),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: Text('Cantidad',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
        ),
        const SizedBox(height: 8),
        Center(
          child: _QtyControl(
            controller: _qtyController,
            primary: primary,
            large: true,
            autofocus: true,
            canDecrement: current > 1,
            canIncrement: current + 1 <= _available,
            onDecrement: () => _setQty(current - 1),
            onIncrement: () => _setQty(current + 1),
            onChanged: (_) => setState(() => _qtyError = null),
            onSubmitted: (_) => _confirm(),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: () => _setQty(_available),
            child: Text('Usar máximo (${_formatQty(_available)})'),
          ),
        ),
        if (_qtyError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _WarningStrip(_qtyError!),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: ElevatedButton.icon(
            onPressed: _confirm,
            icon: const Icon(Icons.add_shopping_cart, size: 20),
            label: const Text('Añadir al consumo'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

/// Marco común de las hojas inferiores: asa, cabecera con volver/cerrar y
/// una barra de progreso opcional por etapas.
class _SheetFrame extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback? onBack;

  /// Etapa actual (0..2) de la cascada; `null` oculta la barra.
  final int? progress;

  const _SheetFrame({
    required this.title,
    required this.child,
    this.onBack,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Row(
                children: [
                  if (onBack != null)
                    IconButton(
                        icon: const Icon(Icons.arrow_back), onPressed: onBack)
                  else
                    const SizedBox(width: 16),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            if (progress != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  children: List.generate(3, (i) {
                    return Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 3,
                        margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                        decoration: BoxDecoration(
                          color:
                              i <= progress! ? primary : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            const Divider(height: 1),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de opción excluyente, con el mismo lenguaje que el selector de
/// tipo de operación de [SgaLocationUnifiedForm].
class _ChoiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color primary;

  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? primary.withOpacity(0.06) : Colors.white,
          border: Border.all(
            color: selected ? primary : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: selected ? primary : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon,
                  size: 16,
                  color: selected ? Colors.white : Colors.grey.shade600),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? primary.withOpacity(0.9)
                          : Colors.grey.shade900,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style:
                        TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyPickerField extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _EmptyPickerField({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              Icon(Icons.search, size: 20, color: Colors.grey.shade600),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label,
                    style:
                        TextStyle(fontSize: 13.5, color: Colors.grey.shade700)),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedImputationCard extends StatelessWidget {
  final Color primary;
  final String code;
  final String title;
  final List<MapEntry<String, String>> chips;
  final VoidCallback onTap;

  const _SelectedImputationCard({
    required this.primary,
    required this.code,
    required this.title,
    required this.chips,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final visible = chips.where((c) => c.value.trim().isNotEmpty).toList();
    return Material(
      color: primary.withOpacity(0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: primary, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.check_circle, size: 18, color: primary),
                  const SizedBox(width: 6),
                  _CodeChip(code),
                  const Spacer(),
                  Text('Cambiar',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: primary)),
                ],
              ),
              if (title.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(title,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ],
              if (visible.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: visible
                      .map((c) => _LabelValue(label: c.key, value: c.value))
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  final Color primary;
  final bool selected;
  final String code;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const _PickerTile({
    required this.primary,
    required this.code,
    required this.title,
    required this.onTap,
    this.selected = false,
    this.subtitle = '',
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? primary.withOpacity(0.06) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected ? primary : Colors.grey.shade200,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (code.isNotEmpty) _CodeChip(code),
                      if (title.isNotEmpty)
                        Text(title,
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w600)),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(subtitle,
                            style: TextStyle(
                                fontSize: 11.5, color: Colors.grey.shade600)),
                      ],
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle, color: primary, size: 20)
                else if (trailing != null)
                  trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip gris monoespaciado para códigos (SKU, OT, CECO), igual que el de las
/// tarjetas de artículo del traslado.
class _CodeChip extends StatelessWidget {
  final String code;
  const _CodeChip(this.code);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _TypeTag extends StatelessWidget {
  final bool isKit;
  final Color primary;
  const _TypeTag({required this.isKit, required this.primary});

  @override
  Widget build(BuildContext context) {
    final color = isKit ? Colors.purple.shade600 : primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isKit ? Icons.widgets_outlined : Icons.inventory_2_outlined,
              size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            isKit ? 'KIT' : 'ARTÍCULO',
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

/// Caja tintada con pares etiqueta/valor, como la de ubicación del slot.
class _InfoBox extends StatelessWidget {
  final Color primary;
  final List<MapEntry<String, String>> chips;
  const _InfoBox({required this.primary, required this.chips});

  @override
  Widget build(BuildContext context) {
    final visible = chips.where((c) => c.value.trim().isNotEmpty).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.04),
        border: Border.all(color: primary.withOpacity(0.15)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        children: visible
            .map((c) => _LabelValue(label: c.key, value: c.value))
            .toList(),
      ),
    );
  }
}

class _LabelValue extends StatelessWidget {
  final String label;
  final String value;
  const _LabelValue({required this.label, required this.value});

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

class _SummaryBadge extends StatelessWidget {
  final Color primary;
  final int count;
  final String text;
  const _SummaryBadge(
      {required this.primary, required this.count, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.07),
        border: Border.all(color: primary.withOpacity(0.28)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: primary,
            child: Text('$count',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
          Text(text,
              style: TextStyle(
                  color: primary, fontSize: 12.5, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _EmptyLinesPlaceholder extends StatelessWidget {
  const _EmptyLinesPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Icon(Icons.shopping_cart_outlined,
              size: 34, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          Text('Aún no hay artículos',
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700)),
          const SizedBox(height: 2),
          Text('Añade los artículos o kits que vas a consumir',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
        ],
      ),
    );
  }
}

/// Control −/cantidad/+ con el mismo aspecto que el de selección de
/// artículos del traslado. Admite decimales en el campo.
class _QtyControl extends StatelessWidget {
  final TextEditingController controller;
  final Color primary;
  final bool canDecrement;
  final bool canIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool large;
  final bool autofocus;

  const _QtyControl({
    required this.controller,
    required this.primary,
    required this.canDecrement,
    required this.canIncrement,
    required this.onDecrement,
    required this.onIncrement,
    required this.onChanged,
    this.onSubmitted,
    this.large = false,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final h = large ? 52.0 : 36.0;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(large ? 12 : 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _qtyBtn('−', canDecrement, onDecrement, h, left: true),
          SizedBox(
            width: large ? 110 : 72,
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              style: TextStyle(
                  fontSize: large ? 22 : 14, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
                isDense: true,
              ),
              onChanged: onChanged,
              onSubmitted: onSubmitted,
            ),
          ),
          _qtyBtn('+', canIncrement, onIncrement, h, left: false),
        ],
      ),
    );
  }

  Widget _qtyBtn(String label, bool enabled, VoidCallback onTap, double h,
      {required bool left}) {
    final r = Radius.circular(large ? 12 : 8);
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: large ? 52 : 32,
        height: h,
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: left
              ? BorderRadius.only(topLeft: r, bottomLeft: r)
              : BorderRadius.only(topRight: r, bottomRight: r),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: large ? 24 : 18,
              fontWeight: FontWeight.w600,
              color: enabled ? primary : Colors.grey.shade300,
            ),
          ),
        ),
      ),
    );
  }
}

class _AvailablePill extends StatelessWidget {
  final num qty;
  final Color primary;
  const _AvailablePill({required this.qty, required this.primary});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '${_formatQty(qty)} disp.',
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700, color: primary),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  const _Pill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700)),
    );
  }
}

class _WarningStrip extends StatelessWidget {
  final String text;
  const _WarningStrip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style: TextStyle(fontSize: 11.5, color: Colors.red.shade700)),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const _EmptyState({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: Colors.grey.shade300),
            const SizedBox(height: 8),
            Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined,
                size: 40, color: Colors.orange.shade300),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;

  const _SearchField({required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return TextField(
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        isDense: true,
      ),
      onChanged: onChanged,
    );
  }
}

class _ConfirmConsumptionDialog extends StatelessWidget {
  final List<MapEntry<String, String>> details;
  const _ConfirmConsumptionDialog({required this.details});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      icon: Icon(Icons.shopping_cart_checkout, color: primary, size: 40),
      title: const Text('Confirmar consumo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.04),
              border: Border.all(color: primary.withOpacity(0.15)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: details
                  .where((d) => d.value.trim().isNotEmpty)
                  .map((d) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 84,
                              child: Text(d.key,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.grey.shade600)),
                            ),
                            Expanded(
                              child: Text(d.value,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          Text(
              'El stock se descontará al confirmar y no se puede deshacer '
              'desde la app.',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Consumir'),
        ),
      ],
    );
  }
}

class _FailedLinesContent extends StatelessWidget {
  final String message;
  final List<Map<String, dynamic>> failedLines;

  const _FailedLinesContent({required this.message, required this.failedLines});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          if (failedLines.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...failedLines.map((f) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CodeChip('${f['matnr'] ?? f['article_id'] ?? ''}'),
                      Text((f['reason'] ?? '').toString(),
                          style: TextStyle(
                              fontSize: 12.5, color: Colors.red.shade800)),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }
}
