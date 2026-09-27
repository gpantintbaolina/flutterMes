import 'dart:async';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_min_stock_inventory.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/pages/sga_direct_consumption_form.dart';
import 'package:flutter_application_1/pages/sga_direct_consumption_logic.dart';
import 'package:flutter_application_1/pages/sga_location_success.dart';
import 'package:flutter_application_1/pages/sga_location_unified_logic.dart';

class SgaLocationUnifiedForm extends StatefulWidget {
  const SgaLocationUnifiedForm({super.key});

  @override
  State<SgaLocationUnifiedForm> createState() => _SgaLocationUnifiedFormState();
}

class _SgaLocationUnifiedFormState extends State<SgaLocationUnifiedForm> {
  String _tipo = 'interno'; // 'interno' | 'cross' | 'consumo'
  int _currentStep = 0;

  List<dynamic> _warehouses = [];
  bool _loadingOptions = false;
  dynamic _selectedWarehouse;
  dynamic _selectedDestWarehouse;

  List<dynamic> _stocks = [];
  bool _loadingStocks = false;
  String _searchQuery = '';

  Map<int, int> _selectedQuantities = {};
  final Map<int, TextEditingController> _qtyControllers = {};

  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _dateTimeController = TextEditingController();
  final TextEditingController _observationsController = TextEditingController();

  bool _loadingSubmit = false;
  int _page = 1;
  bool _hasMore = false;
  Timer? _searchTimer;
  String? _qrData;
  bool _qrConfirmed = false;
  Set<dynamic> _dueArticleIds = {};
  bool _loadingDueArticles = false;

  /// Movimientos internos guardados en esta sesión. El traslado interno se
  /// confirma artículo a artículo, así que hay que acumularlos para poder
  /// resumirlos al finalizar.
  int _internalMoves = 0;
  int _internalUnits = 0;

  /// Permiso de consumo inmediato. Hasta que responde el servidor (o si
  /// falla) la opción «Consumo» no se muestra.
  SgaConsumptionPermissions _consumption = SgaConsumptionPermissions.none;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouseOptions();
      _fetchConsumptionPermissions();
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _plateController.dispose();
    _dateTimeController.dispose();
    _observationsController.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _resetFlow() {
    _searchTimer?.cancel();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    _qtyControllers.clear();
    setState(() {
      _currentStep = 0;
      _selectedWarehouse = null;
      _selectedDestWarehouse = null;
      _stocks = [];
      _selectedQuantities = {};
      _searchQuery = '';
      _page = 1;
      _hasMore = false;
      _qrData = null;
      _qrConfirmed = false;
      _dueArticleIds = {};
      _internalMoves = 0;
      _internalUnits = 0;
      _plateController.clear();
      _dateTimeController.clear();
      _observationsController.clear();
    });
  }

  Future<void> _fetchConsumptionPermissions() async {
    try {
      // Un 401 lo gestiona getDio devolviendo al login.
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/users/my-permissions',
        loader: false,
      );
      if (mounted) {
        setState(() =>
            _consumption = SgaDirectConsumptionLogic.parsePermissions(res));
      }
    } catch (_) {}
  }

  Future<void> _fetchWarehouseOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list',
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      setState(() => _warehouses = data);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  Future<void> _fetchDueArticles() async {
    if (_selectedWarehouse == null) {
      setState(() => _dueArticleIds = {});
      return;
    }
    setState(() => _loadingDueArticles = true);
    try {
      final ids = await SgaMinStockInventory.fetchDueArticleIds(
          context, _selectedWarehouse);
      if (mounted) setState(() => _dueArticleIds = ids);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingDueArticles = false);
    }
  }

  Future<void> _fetchStocks({int page = 1, bool append = false}) async {
    if (_selectedWarehouse == null) return;
    setState(() => _loadingStocks = true);
    if (!append) {
      setState(() {
        _stocks = [];
        _page = 1;
      });
    }
    try {
      final buf = StringBuffer(
          'api/v1/sga/location/slots/stock/list?warehouse_id=$_selectedWarehouse&paginate=15&page=$page');
      if (_searchQuery.trim().isNotEmpty) {
        buf.write('&search=${Uri.encodeQueryComponent(_searchQuery.trim())}');
      }
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: buf.toString(),
        loader: false,
      );
      final pagination = res is Map ? res['data'] : null;
      final List data = (pagination is Map && pagination['data'] is List)
          ? pagination['data']
          : [];
      final lastPage =
          (pagination is Map ? pagination['last_page'] : null) as int? ?? 1;
      if (mounted) {
        setState(() {
          _stocks = append ? [..._stocks, ...data] : data;
          _page = page;
          _hasMore = page < lastPage;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingStocks = false);
    }
  }

  List<DropdownMenuItem> _buildWarehouseItems(
      {Set<dynamic> excluded = const {}}) {
    final seen = <dynamic>{};
    return _warehouses
        .where((o) => !excluded.contains(o['id'] ?? o['value'] ?? o))
        .map((o) {
          final val = o['id'] ?? o['value'] ?? o;
          final label =
              (o['name'] ?? o['label'] ?? o['description'] ?? o).toString();
          if (seen.contains(val)) return null;
          seen.add(val);
          return DropdownMenuItem(value: val, child: Text(label));
        })
        .whereType<DropdownMenuItem>()
        .toList();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null || !mounted) return;
    final dt =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    _dateTimeController.text = SgaLocationUnifiedLogic.formatDateTime(dt);
    setState(() {});
  }

  Future<void> _handleSubmitInternal({
    required String quantity,
    required Map<String, dynamic> stock,
    required num saved,
    required Map destSlot,
  }) async {
    final quantityNum = double.tryParse(quantity.trim()) ?? 0.0;
    final originSlot = stock['slot_id'];
    final slotId = destSlot['id'];
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/location/slots/$originSlot/stock/transfer',
        jsonData: FormData.fromMap({
          'article_id': stock['article_id'],
          'quantity': quantityNum,
          'to_slot_id': slotId,
        }),
      );
      if (mounted) {
        setState(() {
          _internalMoves++;
          _internalUnits += quantityNum.toInt();
          final stockId = stock['id'] as int;
          final newSaved = saved - quantityNum;
          _qtyControllers[stockId]?.text = newSaved.toInt().toString();
          final idx = _stocks.indexWhere((s) => s['id'] == stockId);
          if (idx >= 0) {
            _stocks[idx]['quantity'] =
                ((_stocks[idx]['quantity'] as num?) ?? 0) - quantityNum;
          }
          if (newSaved <= 0) {
            _selectedQuantities.remove(stockId);
          } else {
            _selectedQuantities[stockId] = newSaved.toInt();
          }
        });
        final article = stock['article'] as Map?;
        final originSlotMap = stock['slot'] as Map?;
        await SgaLocationMoveDialog.show(
          context,
          details: [
            MapEntry('Artículo', article?['short_desc']?.toString() ?? ''),
            MapEntry('Código', article?['sku_code']?.toString() ?? ''),
            MapEntry('Cantidad', '${quantityNum.toInt()}'),
            MapEntry('Origen', originSlotMap?['code']?.toString() ?? ''),
            MapEntry('Destino', destSlot['code']?.toString() ?? ''),
          ],
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  Future<void> _handleSubmitCrossDocking({required dynamic slotId}) async {
    if (_qrData == null) return;
    setState(() => _loadingSubmit = true);
    final form = FormData.fromMap({
      'id_warehouse_from': _selectedWarehouse,
      'id_warehouse_to': _selectedDestWarehouse,
      'vehicle_plate': _plateController.text.trim(),
      'datetime': _dateTimeController.text.trim(),
      'slot_id': slotId,
      'observations': _observationsController.text.trim(),
      'articles': _selectedQuantities.entries.map((entry) {
        final stock =
            _stocks.firstWhere((s) => s['id'] == entry.key, orElse: () => {});
        final costCenter =
            (stock['slot'] as Map?)?['cost_center']?.toString().trim() ?? '';
        return {
          'stock_id': entry.key,
          'quantity': entry.value,
          'cost_center': costCenter,
        };
      }).toList(),
      'group_uuid': _qrData,
    });
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/create/crossdocking/slot',
        jsonData: form,
      );
      if (mounted) {
        // Se apaga el loader antes de apilar la pantalla de éxito: si no, el
        // formulario queda debajo en estado "cargando" hasta que se cierra.
        setState(() => _loadingSubmit = false);
        final articles = _selectedQuantities.length;
        final units =
            _selectedQuantities.values.fold<int>(0, (sum, qty) => sum + qty);
        await _showSuccess(
          title: 'Cross docking creado',
          message: 'La orden pasará a estado Recibido cuando el almacén de '
              'destino confirme la entrega.',
          details: [
            MapEntry('Origen', _warehouseName(_selectedWarehouse)),
            MapEntry('Destino', _warehouseName(_selectedDestWarehouse)),
            MapEntry('Artículos', '$articles'),
            MapEntry('Unidades', '$units'),
            MapEntry('Matrícula', _plateController.text.trim()),
            MapEntry('Salida', _dateTimeController.text.trim()),
            MapEntry('ID de transferencia', _qrData ?? ''),
          ],
          newOperationLabel: 'Nuevo cross docking',
        );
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

  String _warehouseName(dynamic id) {
    if (id == null) return '';
    final w = _warehouses.cast<Map?>().firstWhere(
          (e) => e?['id'] == id,
          orElse: () => null,
        );
    return w?['name']?.toString() ?? '';
  }

  /// Muestra la pantalla de finalizado y aplica lo que elija el operario:
  /// encadenar otra operación (deja el formulario limpio) o salir.
  Future<void> _showSuccess({
    required String title,
    required String message,
    required List<MapEntry<String, String>> details,
    required String newOperationLabel,
  }) async {
    final action = await SgaLocationSuccessPage.show(
      context,
      title: title,
      message: message,
      details: details,
      newOperationLabel: newOperationLabel,
    );
    if (!mounted) return;
    if (action == SgaLocationSuccessAction.newOperation) {
      _resetFlow();
    } else {
      Navigator.of(context).pop();
    }
  }

  List<dynamic> get _filteredStocks => _stocks;

  bool get _canSubmitCross => SgaLocationUnifiedLogic.canSubmitCross(
        selectedWarehouse: _selectedWarehouse,
        selectedDestWarehouse: _selectedDestWarehouse,
        selectedQuantities: _selectedQuantities,
        qrConfirmed: _qrConfirmed,
      );

  bool get _anySelectedExceedsStock => _stocks.any((stock) {
        final stockId = stock['id'] as int;
        final qty = _selectedQuantities[stockId] ?? 0;
        if (qty == 0) return false;
        final stockQty = (stock['quantity'] as num?)?.toInt() ?? 0;
        return SgaLocationUnifiedLogic.exceedsStock(qty, stockQty);
      });

  bool _canStepContinue() {
    if (_currentStep == 1 && _anySelectedExceedsStock) return false;
    return SgaLocationUnifiedLogic.canStepContinue(
      currentStep: _currentStep,
      selectedWarehouse: _selectedWarehouse,
      selectedQuantities: _selectedQuantities,
      tipo: _tipo,
      canSubmitCrossValue: _canSubmitCross,
    );
  }

  List<SgaMinStockEntry> _minStockEntries() => [
        for (final stock in _stocks) _minStockEntry(stock),
      ];

  SgaMinStockEntry _minStockEntry(Map stock) {
    final articleId = stock['article_id'];
    final article = stock['article'] as Map?;
    final slot = stock['slot'] as Map?;
    return SgaMinStockEntry(
      articleId: articleId,
      name: article?['short_desc']?.toString() ?? articleId.toString(),
      code: article?['sku_code']?.toString() ?? '',
      minStock: slot?['article']?['min_stock'] ?? article?['min_stock'],
      slotId: slot?['id'],
      slotCode: slot?['code']?.toString() ?? '',
      stockQty: (stock['quantity'] as num?)?.toDouble() ?? 0.0,
      selectedQty: (_selectedQuantities[stock['id'] as int] ?? 0).toDouble(),
    );
  }

  Future<void> _onStepContinue() async {
    if (_currentStep == 0) {
      await _fetchStocks();
      setState(() => _currentStep = 1);
    } else if (_currentStep == 1) {
      if (_tipo == 'cross') {
        final saved = await SgaMinStockInventory.promptIfNeeded(
          context,
          entries: _minStockEntries(),
          dueArticleIds: _dueArticleIds,
          warehouseId: _selectedWarehouse,
        );
        if (!mounted) return;
        if (saved != null) {
          if (saved == true) await _fetchStocks();
          if (!mounted) return;
          await _fetchDueArticles();
          if (!mounted) return;
        } else {
          final now = DateTime.now();
          setState(() {
            _qrData = now.toIso8601String();
            _qrConfirmed = false;
            _currentStep = 2;
            _dateTimeController.text =
                SgaLocationUnifiedLogic.formatDateTime(now);
          });
        }
      } else {
        setState(() => _currentStep = 2);
      }
    } else if (_currentStep == 2) {
      if (_tipo == 'cross') {
        final slot = await showModalBottomSheet<Map>(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (_) => SgaSlotsPickerSheet(
            warehouseId: _selectedWarehouse,
            fetchingSlots:
                'api/v1/sga/location/slots/dependency/crossdocking?warehouse_id=$_selectedWarehouse',
          ),
        );
        if (slot == null || !mounted) return;
        await _handleSubmitCrossDocking(slotId: slot['id']);
      } else {
        if (!mounted) return;
        // Sin ningún traslado guardado no hay nada que celebrar: se sale sin
        // pantalla de confirmación.
        if (_internalMoves == 0) {
          Navigator.of(context).pop();
          return;
        }
        await _showSuccess(
          title: 'Traslado interno completado',
          message: _internalMoves == 1
              ? 'Se ha registrado 1 movimiento de ubicación.'
              : 'Se han registrado $_internalMoves movimientos de ubicación.',
          details: [
            MapEntry('Almacén', _warehouseName(_selectedWarehouse)),
            MapEntry('Movimientos', '$_internalMoves'),
            MapEntry('Unidades trasladadas', '$_internalUnits'),
          ],
          newOperationLabel: 'Nuevo movimiento',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ScaffoldGetAssetsComponent(
      codeTitle: switch (_tipo) {
        'interno' => 'Ubicaciones SGA',
        'cross' => 'Crossdocking SGA',
        _ => 'Consumo SGA',
      },
      goBack: true,
      widgetList: [
        if (_tipo != 'consumo' &&
            (_loadingOptions ||
                _loadingStocks ||
                _loadingSubmit ||
                _loadingDueArticles))
          const LinearProgressIndicator(),

        // ── Type switcher ──────────────────────────────────
        _buildTypeSwitcher(primary),

        if (_tipo == 'consumo' && _consumption.isUsable)
          SgaDirectConsumptionForm(
            allowedWarehouseIds: _consumption.warehouseIds,
          )
        else
          // ── Stepper ────────────────────────────────────────
          Stepper(
            currentStep: _currentStep,
            physics: const NeverScrollableScrollPhysics(),
            controlsBuilder: (ctx, details) {
              final isLast = _currentStep == 2;
              final canContinue = _canStepContinue();
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    ElevatedButton(
                      onPressed: (canContinue &&
                              !_loadingSubmit &&
                              !_loadingStocks &&
                              !_loadingDueArticles)
                          ? details.onStepContinue
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _loadingSubmit && isLast
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text(isLast
                              ? (_tipo == 'cross' ? 'Crear orden' : 'Finalizar')
                              : 'Siguiente'),
                    ),
                    if (_currentStep > 0) ...[
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: (_loadingSubmit || _loadingStocks)
                            ? null
                            : details.onStepCancel,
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
            onStepContinue: _onStepContinue,
            onStepCancel: () {
              if (_currentStep > 0) {
                final next = _currentStep - 1;
                setState(() => _currentStep = next);
                if (next == 1) _fetchStocks();
              }
            },
            steps: [
              _buildStep0(primary),
              _buildStep1(primary),
              _buildStep2(primary),
            ],
          ),
      ],
    );
  }

  /// Con el permiso de consumo hay tres opciones y se desplazan en
  /// horizontal; sin él quedan las dos de siempre repartiendo el ancho.
  Widget _buildTypeSwitcher(Color primary) {
    final types = [
      (
        'interno',
        'Ubicación interna',
        'Mover dentro del almacén',
        Icons.list_alt_outlined
      ),
      ('cross', 'Cross Docking', 'Entre almacenes', Icons.swap_horiz),
      if (_consumption.isUsable)
        ('consumo', 'Consumo', 'Por OT o CECO', Icons.shopping_cart_checkout),
    ];
    final scrollable = types.length > 2;

    Widget card((String, String, String, IconData) t) => _TypeCard(
          title: t.$2,
          subtitle: t.$3,
          icon: t.$4,
          selected: _tipo == t.$1,
          primary: primary,
          onTap: () {
            if (_tipo != t.$1) {
              setState(() => _tipo = t.$1);
              _resetFlow();
            }
          },
        );

    final children = <Widget>[
      for (var i = 0; i < types.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        scrollable
            ? SizedBox(width: 190, child: card(types[i]))
            : Expanded(child: card(types[i])),
      ],
    ];

    const padding = EdgeInsets.fromLTRB(16, 16, 16, 4);
    return scrollable
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: padding,
            child: Row(children: children),
          )
        : Padding(padding: padding, child: Row(children: children));
  }

  // ── Step 0: Warehouse ──────────────────────────────────────────────────────

  Step _buildStep0(Color primary) {
    final selectedLabel = _selectedWarehouse != null
        ? (_warehouses
                .cast<Map?>()
                .firstWhere(
                  (w) => w?['id'] == _selectedWarehouse,
                  orElse: () => null,
                )?['name']
                ?.toString() ??
            '')
        : '';
    return Step(
      title: Text(_tipo == 'interno' ? 'Almacén' : 'Almacén origen'),
      subtitle: _currentStep > 0 && selectedLabel.isNotEmpty
          ? Text(selectedLabel,
              style: TextStyle(fontSize: 11.5, color: primary))
          : null,
      isActive: _currentStep >= 0,
      state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_loadingOptions) const LinearProgressIndicator(),
          const SizedBox(height: 4),
          SelectComponent(
            label: _tipo == 'interno'
                ? 'Seleccionar almacén'
                : 'Almacén de origen',
            items: _buildWarehouseItems(),
            value: _selectedWarehouse,
            onChanged: (v) {
              setState(() {
                _selectedWarehouse = v;
                _stocks = [];
                _selectedQuantities = {};
              });
              if (v != null) _fetchDueArticles();
            },
            validator: (v) => v == null ? 'Requerido' : null,
          ),
        ],
      ),
    );
  }

  // ── Step 1: Articles ───────────────────────────────────────────────────────

  Step _buildStep1(Color primary) {
    final filtered = _filteredStocks;
    return Step(
      title: Text(
          _tipo == 'interno' ? 'Seleccionar artículos' : 'Artículos a recoger'),
      isActive: _currentStep >= 1,
      state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search
          TextField(
            decoration: InputDecoration(
              hintText: 'Buscar artículo',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              isDense: true,
            ),
            onChanged: (v) {
              setState(() => _searchQuery = v);
              _searchTimer?.cancel();
              _searchTimer = Timer(const Duration(seconds: 3), () {
                _fetchStocks();
              });
            },
          ),
          const SizedBox(height: 10),

          // Selection badge
          if (_selectedQuantities.isNotEmpty)
            Container(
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
                    child: Text(
                      '${_selectedQuantities.length}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_selectedQuantities.length} artículo(s) seleccionado(s)',
                    style: TextStyle(
                        color: primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),

          if (_loadingStocks)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('Sin resultados',
                    style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            ...filtered.map((stock) => _buildArticleCard(stock, primary)),

          if (_hasMore && !_loadingStocks)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _fetchStocks(page: _page + 1, append: true),
                  child: const Text('Cargar más'),
                ),
              ),
            ),
          if (_loadingStocks && _stocks.isNotEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildArticleCard(dynamic stock, Color primary) {
    final stockId = stock['id'] as int;
    final article = stock['article'] as Map?;
    final slot = stock['slot'] as Map?;
    final shortDesc = article?['short_desc']?.toString() ?? '';
    final articleCode = article?['sku_code']?.toString() ?? '';
    final stockQty = (stock['quantity'] as num?)?.toInt() ?? 0;
    final qty = _selectedQuantities[stockId] ?? 0;
    final isSelected = qty > 0;
    final exceeds = SgaLocationUnifiedLogic.exceedsStock(qty, stockQty);

    final slotCode = slot?['code']?.toString() ?? '';
    final slotDenominacion = slot?['denominacion']?.toString() ?? '';
    final slotNave = slot?['nave']?.toString() ?? '';
    final slotPasillo = slot?['pasillo']?.toString() ?? '';
    final slotAltura = slot?['altura']?.toString() ?? '';
    final slotProfundidad = slot?['profundidad']?.toString() ?? '';

    final ctrl = _qtyControllers[stockId] ??
        TextEditingController(text: qty > 0 ? qty.toString() : '');
    _qtyControllers[stockId] = ctrl;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: isSelected ? primary : Colors.grey.shade200,
          width: isSelected ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: isSelected
            ? [
                BoxShadow(
                    color: primary.withOpacity(0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2))
              ]
            : null,
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Article code chip
          if (articleCode.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                articleCode,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          Text(shortDesc,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            '$stockQty disponibles',
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),

          // Slot info
          if (slot != null)
            Container(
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
                children: [
                  if (slotCode.isNotEmpty)
                    _SlotChip(label: 'Código', value: slotCode),
                  if (slotDenominacion.isNotEmpty)
                    _SlotChip(label: 'Denominación', value: slotDenominacion),
                  if (slotNave.isNotEmpty)
                    _SlotChip(label: 'Nave', value: slotNave),
                  if (slotPasillo.isNotEmpty)
                    _SlotChip(label: 'Pasillo', value: slotPasillo),
                  if (slotAltura.isNotEmpty)
                    _SlotChip(label: 'Altura', value: slotAltura),
                  if (slotProfundidad.isNotEmpty)
                    _SlotChip(label: 'Profundidad', value: slotProfundidad),
                ],
              ),
            ),
          const SizedBox(height: 10),

          // Qty row
          Row(
            children: [
              Text('Cantidad',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              const Spacer(),
              // +/- control
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _QtyBtn(
                      label: '−',
                      enabled: qty > 0,
                      primary: primary,
                      onTap: () {
                        final nq = qty - 1;
                        setState(() {
                          if (nq <= 0) {
                            _selectedQuantities.remove(stockId);
                            ctrl.clear();
                          } else {
                            _selectedQuantities[stockId] = nq;
                            ctrl.text = nq.toString();
                          }
                        });
                      },
                    ),
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: ctrl,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                          isDense: true,
                        ),
                        onChanged: (v) {
                          final n = int.tryParse(v);
                          setState(() {
                            if (n == null || n == 0) {
                              _selectedQuantities.remove(stockId);
                            } else {
                              final clamped =
                                  SgaLocationUnifiedLogic.clampQuantity(
                                      n, stockQty);
                              _selectedQuantities[stockId] = clamped;
                              if (clamped != n) {
                                ctrl.text = clamped.toString();
                                ctrl.selection = TextSelection.fromPosition(
                                  TextPosition(offset: ctrl.text.length),
                                );
                              }
                            }
                          });
                        },
                      ),
                    ),
                    _QtyBtn(
                      label: '+',
                      enabled: qty < stockQty,
                      primary: primary,
                      onTap: () {
                        final nq = qty + 1;
                        setState(() {
                          _selectedQuantities[stockId] = nq;
                          ctrl.text = nq.toString();
                        });
                      },
                    ),
                  ],
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() {
                    _selectedQuantities.remove(stockId);
                    ctrl.clear();
                  }),
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: Colors.grey.shade100,
                    child:
                        const Icon(Icons.close, size: 14, color: Colors.grey),
                  ),
                ),
              ],
            ],
          ),

          if (exceeds)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Excede el stock disponible',
                  style: TextStyle(fontSize: 11.5, color: Colors.red.shade700),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Step 2: Confirm ────────────────────────────────────────────────────────

  Step _buildStep2(Color primary) {
    return Step(
      title:
          Text(_tipo == 'interno' ? 'Guardar artículos' : 'Destino y detalles'),
      isActive: _currentStep >= 2,
      state: StepState.indexed,
      content: _tipo == 'interno'
          ? _buildStep2Internal(primary)
          : _buildStep2Cross(primary),
    );
  }

  Widget _buildStep2Internal(Color primary) {
    final selectedStocks = _stocks
        .where((s) => _selectedQuantities.containsKey(s['id'] as int))
        .toList();

    if (selectedStocks.isEmpty) {
      return const Text('Sin artículos seleccionados');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: selectedStocks.map((stock) {
        final stockId = stock['id'] as int;
        final article = stock['article'] as Map?;
        final slot = stock['slot'] as Map?;
        final shortDesc = article?['short_desc']?.toString() ?? '';
        final articleCode = article?['sku_code']?.toString() ?? '';
        final slotCode = slot?['code']?.toString() ?? '';
        final slotDenominacion = slot?['denominacion']?.toString() ?? '';
        final slotNave = slot?['nave']?.toString() ?? '';
        final slotPasillo = slot?['pasillo']?.toString() ?? '';
        final slotAltura = slot?['altura']?.toString() ?? '';
        final slotProfundidad = slot?['profundidad']?.toString() ?? '';
        final slotCostCenter = slot?['cost_center']?.toString().trim() ?? '';
        final saved = _selectedQuantities[stockId] ?? 0;
        final ctrl = _qtyControllers[stockId] ??
            TextEditingController(text: saved.toString());
        _qtyControllers[stockId] = ctrl;
        if (ctrl.text != saved.toString()) ctrl.text = saved.toString();

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (articleCode.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    articleCode,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey,
                    ),
                  ),
                ),
              Text(shortDesc,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              Text('Disponible: $saved',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              const SizedBox(height: 8),
              if (slot != null)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.04),
                    border: Border.all(color: primary.withOpacity(0.15)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (slotCode.isNotEmpty)
                        _SlotChip(label: 'Código', value: slotCode),
                      if (slotDenominacion.isNotEmpty)
                        _SlotChip(
                            label: 'Denominación', value: slotDenominacion),
                      if (slotNave.isNotEmpty)
                        _SlotChip(label: 'Nave', value: slotNave),
                      if (slotPasillo.isNotEmpty)
                        _SlotChip(label: 'Pasillo', value: slotPasillo),
                      if (slotAltura.isNotEmpty)
                        _SlotChip(label: 'Altura', value: slotAltura),
                      if (slotProfundidad.isNotEmpty)
                        _SlotChip(label: 'Profundidad', value: slotProfundidad),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: ctrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: 'Cantidad',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        isDense: true,
                      ),
                      onChanged: (v) {
                        final n = int.tryParse(v);
                        if (n == null) return;
                        if (n > saved) {
                          ctrl.text = saved.toString();
                          ctrl.selection = TextSelection.fromPosition(
                            TextPosition(offset: ctrl.text.length),
                          );
                        } else {
                          setState(() => _selectedQuantities[stockId] = n);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () async {
                      final fetchingSlots = StringBuffer(
                          'api/v1/sga/location/slots/list?paginate=15&warehouse_id=$_selectedWarehouse');
                      if (slotCostCenter.isNotEmpty) {
                        fetchingSlots.write(
                            '&cost_center=${Uri.encodeQueryComponent(slotCostCenter)}');
                      }
                      final slot = await showModalBottomSheet<Map>(
                        context: context,
                        isScrollControlled: true,
                        builder: (ctx) => SgaSlotsPickerSheet(
                          warehouseId: _selectedWarehouse,
                          fetchingSlots: fetchingSlots.toString(),
                          excludeSlotId: stock['slot_id'],
                        ),
                      );
                      if (slot == null) return;
                      await _handleSubmitInternal(
                        quantity: ctrl.text,
                        stock: stock,
                        saved: saved.toDouble(),
                        destSlot: slot,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Future<void> _printQr() async {
    if (_qrData == null) return;
    final destWarehouse = _warehouses.cast<Map?>().firstWhere(
          (w) => w?['id'] == _selectedDestWarehouse,
          orElse: () => null,
        );
    final wCode = destWarehouse?['code']?.toString() ?? '';
    final wLocation = destWarehouse?['location']?.toString() ?? '';
    final wPhone = destWarehouse?['phone']?.toString() ?? '';
    final wEmail = destWarehouse?['email']?.toString() ?? '';
    final obs = _observationsController.text.trim();

    final qrPainter = QrPainter(
      data: _qrData!,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      color: const ui.Color(0xFF000000),
      emptyColor: const ui.Color(0xFFFFFFFF),
    );
    final imageData = await qrPainter.toImageData(512);
    if (imageData == null) return;
    final bytes = imageData.buffer.asUint8List();

    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final dateStr =
        '${two(now.day)}/${two(now.month)}/${now.year}  ${two(now.hour)}:${two(now.minute)}';

    final selectedArticles = SgaLocationUnifiedLogic.buildPrintArticles(
        _stocks, _selectedQuantities);

    final labelStyle = pw.TextStyle(
        fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700);
    final valueStyle =
        pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
    final captionStyle = pw.TextStyle(fontSize: 7, color: PdfColors.grey600);

    await Printing.layoutPdf(
      onLayout: (_) async {
        final pdf = pw.Document();
        final img = pw.MemoryImage(bytes);
        pdf.addPage(pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // ── Header ─────────────────────────────────────────
              pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey900,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('CROSS DOCKING',
                        style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                            letterSpacing: 1.5)),
                    pw.Text('ALBARÁN DE ENTREGA',
                        style: pw.TextStyle(
                            fontSize: 7,
                            color: PdfColors.grey300,
                            letterSpacing: 0.8)),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // ── Body: QR + info ────────────────────────────────
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // QR box
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border:
                          pw.Border.all(color: PdfColors.grey300, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Image(img, width: 130, height: 130),
                        pw.SizedBox(height: 4),
                        pw.Text('Escanear para validar',
                            style: pw.TextStyle(
                                fontSize: 6.5, color: PdfColors.grey600)),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 14),

                  // Info block
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        // UUID
                        pw.Container(
                          width: double.infinity,
                          padding: const pw.EdgeInsets.all(6),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.grey100,
                            borderRadius: pw.BorderRadius.circular(3),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('ID DE TRANSFERENCIA', style: labelStyle),
                              pw.SizedBox(height: 2),
                              pw.Text(_qrData!,
                                  style: pw.TextStyle(
                                      fontSize: 6.5, color: PdfColors.grey800),
                                  maxLines: 2),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 8),

                        // Fecha
                        pw.Text('FECHA DE EMISIÓN', style: labelStyle),
                        pw.SizedBox(height: 2),
                        pw.Text(dateStr, style: valueStyle),
                        pw.SizedBox(height: 8),

                        // Almacén destino
                        if (wCode.isNotEmpty || wLocation.isNotEmpty) ...[
                          pw.Text('ALMACÉN DESTINO', style: labelStyle),
                          pw.SizedBox(height: 2),
                          if (wCode.isNotEmpty)
                            pw.Text(wCode, style: valueStyle),
                          if (wLocation.isNotEmpty)
                            pw.Text(wLocation, style: captionStyle),
                          pw.SizedBox(height: 8),
                        ],

                        // Contacto
                        if (wPhone.isNotEmpty || wEmail.isNotEmpty) ...[
                          pw.Text('CONTACTO', style: labelStyle),
                          pw.SizedBox(height: 2),
                          if (wPhone.isNotEmpty)
                            pw.Text(wPhone, style: captionStyle),
                          if (wEmail.isNotEmpty)
                            pw.Text(wEmail, style: captionStyle),
                        ],
                      ],
                    ),
                  ),
                ],
              ),

              // ── Artículos ──────────────────────────────────────
              if (selectedArticles.isNotEmpty) ...[
                pw.SizedBox(height: 14),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('ARTÍCULOS A TRASLADAR', style: labelStyle),
                      pw.SizedBox(height: 6),
                      // Header row
                      pw.Row(
                        children: [
                          pw.Expanded(
                            flex: 3,
                            child: pw.Text('Artículo',
                                style: pw.TextStyle(
                                    fontSize: 7.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColors.grey700)),
                          ),
                          pw.SizedBox(width: 6),
                          pw.Text('Uds.',
                              style: pw.TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.grey700)),
                        ],
                      ),
                      pw.Divider(color: PdfColors.grey300, thickness: 0.5),
                      pw.SizedBox(height: 2),
                      ...selectedArticles.map((a) => pw.Padding(
                            padding:
                                const pw.EdgeInsets.symmetric(vertical: 2.5),
                            child: pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Expanded(
                                  flex: 3,
                                  child: pw.Column(
                                    crossAxisAlignment:
                                        pw.CrossAxisAlignment.start,
                                    children: [
                                      if ((a['code'] as String).isNotEmpty)
                                        pw.Text(a['code'] as String,
                                            style: pw.TextStyle(
                                                fontSize: 6.5,
                                                color: PdfColors.grey600,
                                                fontWeight:
                                                    pw.FontWeight.bold)),
                                      pw.Text(a['desc'] as String,
                                          style: pw.TextStyle(
                                              fontSize: 8,
                                              color: PdfColors.black)),
                                    ],
                                  ),
                                ),
                                pw.SizedBox(width: 6),
                                pw.Text(
                                  '${a['qty']}',
                                  style: pw.TextStyle(
                                      fontSize: 8,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColors.black),
                                ),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
              ],

              // ── Observaciones ──────────────────────────────────
              if (obs.isNotEmpty) ...[
                pw.SizedBox(height: 12),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('OBSERVACIONES', style: labelStyle),
                      pw.SizedBox(height: 3),
                      pw.Text(obs,
                          style: pw.TextStyle(
                              fontSize: 8.5, color: PdfColors.grey800)),
                    ],
                  ),
                ),
              ],

              // ── Footer ─────────────────────────────────────────
              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300, thickness: 0.5),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Documento generado el $dateStr',
                      style: pw.TextStyle(
                          fontSize: 6.5, color: PdfColors.grey500)),
                  pw.Text('GetAssets-e · SGA',
                      style: pw.TextStyle(
                          fontSize: 6.5, color: PdfColors.grey500)),
                ],
              ),
            ],
          ),
        ));
        return pdf.save();
      },
    );
  }

  Widget _buildStep2Cross(Color primary) {
    final destWarehouse = _warehouses.cast<Map?>().firstWhere(
          (w) => w?['id'] == _selectedDestWarehouse,
          orElse: () => null,
        );
    final wCode = destWarehouse?['code']?.toString() ?? '';
    final wLocation = destWarehouse?['location']?.toString() ?? '';
    final wPhone = destWarehouse?['phone']?.toString() ?? '';
    final wEmail = destWarehouse?['email']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        SelectComponent(
          label: 'Almacén de destino',
          items: _buildWarehouseItems(
            excluded: _selectedWarehouse != null ? {_selectedWarehouse} : {},
          ),
          value: _selectedDestWarehouse,
          onChanged: (v) => setState(() => _selectedDestWarehouse = v),
          validator: (v) => v == null ? 'Requerido' : null,
        ),
        if (destWarehouse != null &&
            [wCode, wLocation, wPhone, wEmail].any((s) => s.isNotEmpty)) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.04),
              border: Border.all(color: primary.withOpacity(0.15)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                if (wCode.isNotEmpty) _SlotChip(label: 'Código', value: wCode),
                if (wLocation.isNotEmpty)
                  _SlotChip(label: 'Ubicación', value: wLocation),
                if (wPhone.isNotEmpty)
                  _SlotChip(label: 'Teléfono', value: wPhone),
                if (wEmail.isNotEmpty) _SlotChip(label: 'Email', value: wEmail),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextFieldComponent(
          label: 'Matrícula del vehículo',
          controller: _plateController,
        ),
        const SizedBox(height: 12),
        TextFieldComponent(
          label: 'Fecha y hora de salida',
          controller: _dateTimeController,
          readOnly: true,
          onTap: _pickDateTime,
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _observationsController,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'Observaciones',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            isDense: true,
          ),
        ),
        const SizedBox(height: 16),

        // QR section
        if (_qrData != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey.shade200),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                const Text('Código QR del transportista',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(_qrData!,
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                QrImageView(
                  data: _qrData!,
                  version: QrVersions.auto,
                  size: 180,
                  backgroundColor: Colors.white,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _printQr,
                    icon: const Icon(Icons.print, size: 18),
                    label: const Text('Imprimir / Descargar QR'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Confirmo que he impreso y entregado el QR al transportista',
                    style: TextStyle(fontSize: 13),
                  ),
                  value: _qrConfirmed,
                  onChanged: (v) => setState(() => _qrConfirmed = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: primary.withOpacity(0.06),
            border: Border.all(color: primary.withOpacity(0.22)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, color: primary, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                    children: const [
                      TextSpan(text: 'La orden pasará a estado '),
                      TextSpan(
                        text: 'Recibido',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextSpan(
                          text:
                              ' cuando el otro almacén confirme que ha sido recibido.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _TypeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color primary;

  const _TypeCard({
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
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? primary.withOpacity(0.06) : Colors.white,
          border: Border.all(
            color: selected ? primary : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? [
                  BoxShadow(
                      color: primary.withOpacity(0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ]
              : null,
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: selected ? primary : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : Colors.grey.shade600,
              ),
            ),
            const SizedBox(width: 10),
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

class _QtyBtn extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final Color primary;

  const _QtyBtn({
    required this.label,
    required this.enabled,
    required this.onTap,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 32,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: label == '−'
              ? const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                )
              : const BorderRadius.only(
                  topRight: Radius.circular(8),
                  bottomRight: Radius.circular(8),
                ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: enabled ? primary : Colors.grey.shade300,
            ),
          ),
        ),
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  final String label;
  final String value;

  const _SlotChip({required this.label, required this.value});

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
