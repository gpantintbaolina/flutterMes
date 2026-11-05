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
import 'package:flutter_application_1/services/sga_my_warehouses.dart';
import 'package:flutter_application_1/services/sga_min_stock_inventory.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter_application_1/components/sga_kit_scan_result.dart';
import 'package:flutter_application_1/components/sga_kit_transfer_sheet.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/pages/sga_location_success.dart';
import 'package:flutter_application_1/pages/sga_location_unified_logic.dart';

class SgaLocationUnifiedForm extends StatefulWidget {
  const SgaLocationUnifiedForm({super.key});

  @override
  State<SgaLocationUnifiedForm> createState() => _SgaLocationUnifiedFormState();
}

class _SgaLocationUnifiedFormState extends State<SgaLocationUnifiedForm> {
  String _tipo = 'interno'; // 'interno' | 'cross'
  int _currentStep = 0;

  List<dynamic> _warehouses = [];
  // Origen: solo los almacenes asignados al usuario. Destino: todos (_warehouses).
  List<dynamic> _myWarehouses = [];
  bool _loadingOptions = false;
  dynamic _selectedWarehouse;
  dynamic _selectedDestWarehouse;

  List<dynamic> _stocks = [];
  bool _loadingStocks = false;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  /// El listado arranca plegado (3 primeros + los seleccionados): lo normal es
  /// buscar o escanear. Con búsqueda o filtro por código se muestra entero.
  static const int _collapsedCount = 3;
  bool _showAllStocks = false;
  int _totalStocks = 0;

  /// Artículo elegido al leer un QR / código de barras (search-by-code):
  /// filtra el listado por `article_id`. {id, label}
  Map<String, dynamic>? _articleFilter;
  bool _searchingCode = false;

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

  /// Traslado interno: slot destino elegido por stock (clave: id del stock).
  /// Se preselecciona la ubicación preferente del artículo si la tiene.
  final Map<int, Map<String, dynamic>> _destSlotByStock = {};

  /// Ubicaciones preferentes (slot + `is_main`) por stock, para marcar el
  /// destino y pasarlas al picker. Se piden una vez por stock.
  final Map<int, List<Map<String, dynamic>>> _preferredByStock = {};

  /// Cross docking: lotes de kit del almacén origen (`kits/stock/list`).
  List<dynamic> _kitStocks = [];
  bool _loadingKits = false;

  /// Cross docking: kits a trasladar por lote (clave: kit_stock_id).
  Map<int, int> _selectedKits = {};
  final Map<int, TextEditingController> _kitQtyControllers = {};

  /// Kit elegido al leer un código (search-by-code → `kits`): filtra los
  /// lotes de kit y oculta el listado de artículos. {id, label}
  Map<String, dynamic>? _kitFilter;

  /// Ubicación interna (paso 3): destino, preferentes y cantidad por lote de
  /// kit (clave: kit_stock_id). Igual que los artículos, en mapas aparte para
  /// no mezclar ids de stock de artículo con ids de lote de kit.
  final Map<int, Map<String, dynamic>> _kitDestSlot = {};
  final Map<int, List<Map<String, dynamic>>> _kitPreferred = {};
  final Map<int, TextEditingController> _kitStep3Ctrls = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _fetchWarehouseOptions());
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchCtrl.dispose();
    _plateController.dispose();
    _dateTimeController.dispose();
    _observationsController.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    for (final c in _kitQtyControllers.values) {
      c.dispose();
    }
    for (final c in _kitStep3Ctrls.values) {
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
    for (final c in _kitQtyControllers.values) {
      c.dispose();
    }
    _kitQtyControllers.clear();
    for (final c in _kitStep3Ctrls.values) {
      c.dispose();
    }
    _kitStep3Ctrls.clear();
    setState(() {
      _currentStep = 0;
      _kitStocks = [];
      _selectedKits = {};
      _kitFilter = null;
      _selectedWarehouse = null;
      _selectedDestWarehouse = null;
      _stocks = [];
      _selectedQuantities = {};
      _searchQuery = '';
      _searchCtrl.clear();
      _articleFilter = null;
      _showAllStocks = false;
      _page = 1;
      _hasMore = false;
      _qrData = null;
      _qrConfirmed = false;
      _dueArticleIds = {};
      _internalMoves = 0;
      _internalUnits = 0;
      _destSlotByStock.clear();
      _preferredByStock.clear();
      _kitDestSlot.clear();
      _kitPreferred.clear();
      _plateController.clear();
      _dateTimeController.clear();
      _observationsController.clear();
    });
    _selectDefaultWarehouse();
  }

  void _selectDefaultWarehouse() {
    final id = sgaDefaultWarehouseId(_myWarehouses, _selectedWarehouse);
    if (id != null && id != _selectedWarehouse) _onWarehouseSelected(id);
  }

  void _onWarehouseSelected(dynamic v) {
    setState(() {
      _selectedWarehouse = v;
      _stocks = [];
      _selectedQuantities = {};
      _destSlotByStock.clear();
      _preferredByStock.clear();
      _kitDestSlot.clear();
      _kitPreferred.clear();
      _kitStocks = [];
      _selectedKits = {};
      _kitFilter = null;
    });
    for (final c in _kitQtyControllers.values) {
      c.clear();
    }
    if (v != null) _fetchDueArticles();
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
      final mine = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
      );
      final mineData = (mine is Map && mine['data'] is List)
          ? mine['data']
          : (mine is List ? mine : []);
      setState(() {
        _warehouses = data;
        _myWarehouses = mineData;
      });
      _selectDefaultWarehouse();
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

  /// Lotes de kit (con stock) del almacén: en cross docking se eligen para el
  /// traslado; en ubicación interna se reubican uno a uno (TOBALINA-1037).
  Future<void> _fetchKitStocks() async {
    if (_selectedWarehouse == null) return;
    setState(() => _loadingKits = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/list?warehouse_id=$_selectedWarehouse',
        loader: false,
      );
      final raw = res is Map ? res['data'] : null;
      final List data = raw is List
          ? raw
          : (raw is Map && raw['data'] is List ? raw['data'] : []);
      if (!mounted) return;
      setState(() {
        _kitStocks = data
            .whereType<Map>()
            .where((k) => ((k['quantity'] as num?) ?? 0) > 0)
            .toList();
        // Quitar selecciones de lotes que ya no existen.
        final ids = _kitStocks.map((k) => k['id']).toSet();
        _selectedKits.removeWhere((id, _) => !ids.contains(id));
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingKits = false);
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
      if (_articleFilter != null) {
        buf.write('&article_id=${_articleFilter!['id']}');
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
      final total =
          int.tryParse('${pagination is Map ? pagination['total'] : ''}') ??
              data.length;
      if (mounted) {
        setState(() {
          _stocks = append ? [..._stocks, ...data] : data;
          _page = page;
          _hasMore = page < lastPage;
          _totalStocks = total;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingStocks = false);
    }
  }

  List<DropdownMenuItem> _buildWarehouseItems(
      {Set<dynamic> excluded = const {}, List<dynamic>? source}) {
    final seen = <dynamic>{};
    return (source ?? _warehouses)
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
            _destSlotByStock.remove(stockId);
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

  /// Reubica un lote de kit (`POST kits/stock/transfer`) y muestra la misma
  /// confirmación que un artículo.
  Future<void> _handleSubmitInternalKit({
    required String quantity,
    required Map kitStock,
    required num saved,
    required Map destSlot,
  }) async {
    final quantityNum = double.tryParse(quantity.trim()) ?? 0.0;
    if (quantityNum <= 0) return;
    final kitStockId = kitStock['id'] as int;
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/transfer',
        jsonData: FormData.fromMap({
          'kit_stock_id': kitStockId,
          'quantity': quantityNum,
          'to_slot_id': destSlot['id'],
        }),
      );
      if (!mounted) return;
      setState(() {
        _internalMoves++;
        _internalUnits += quantityNum.toInt();
        final newSaved = saved - quantityNum;
        _kitStep3Ctrls[kitStockId]?.text = newSaved.toInt().toString();
        final idx = _kitStocks.indexWhere((k) => k['id'] == kitStockId);
        if (idx >= 0) {
          _kitStocks[idx]['quantity'] =
              ((_kitStocks[idx]['quantity'] as num?) ?? 0) - quantityNum;
        }
        if (newSaved <= 0) {
          _selectedKits.remove(kitStockId);
          _kitDestSlot.remove(kitStockId);
          _kitQtyControllers[kitStockId]?.clear();
        } else {
          _selectedKits[kitStockId] = newSaved.toInt();
        }
      });
      final kit = (kitStock['kit'] as Map?) ?? {};
      final originSlotMap = kitStock['slot'] as Map?;
      await SgaLocationMoveDialog.show(
        context,
        details: [
          MapEntry('Kit', kit['name']?.toString() ?? ''),
          MapEntry('Código', kit['sku_code']?.toString() ?? ''),
          MapEntry('Cantidad', '${quantityNum.toInt()}'),
          MapEntry('Origen', originSlotMap?['code']?.toString() ?? ''),
          MapEntry('Destino', destSlot['code']?.toString() ?? ''),
        ],
      );
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  /// Pide las ubicaciones preferentes de cada stock seleccionado (mismo
  /// almacén y centro de coste que el slot origen, sin el propio slot
  /// origen) y preselecciona la primera como destino si el operario aún no
  /// ha elegido uno.
  Future<void> _fetchPreferredSlotsInternal() async {
    final pending = _stocks
        .where((s) =>
            _selectedQuantities.containsKey(s['id'] as int) &&
            !_preferredByStock.containsKey(s['id'] as int))
        .toList();
    await Future.wait(pending.map((stock) async {
      final stockId = stock['id'] as int;
      final slot = stock['slot'] as Map?;
      final costCenter = slot?['cost_center']?.toString().trim() ?? '';
      try {
        final res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/sga/articles/${stock['article_id']}/preferred-slots'
              '?warehouse_id=$_selectedWarehouse'
              '&cost_center=${Uri.encodeQueryComponent(costCenter)}'
              '&exclude_slot_id=${stock['slot_id']}',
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
          _preferredByStock[stockId] = list;
          // No pisar una elección manual.
          if (list.isNotEmpty && !_destSlotByStock.containsKey(stockId)) {
            _destSlotByStock[stockId] = list.first;
          }
        });
      } catch (_) {}
    }));

    // Kits seleccionados: preferentes del kit (TOBALINA-1037).
    final pendingKits = _kitStocks
        .whereType<Map>()
        .where((k) =>
            _selectedKits.containsKey(k['id'] as int) &&
            !_kitPreferred.containsKey(k['id'] as int))
        .toList();
    await Future.wait(pendingKits.map((kitStock) async {
      final kitStockId = kitStock['id'] as int;
      final kitId = kitStock['kit_id'] ?? (kitStock['kit'] as Map?)?['id'];
      final costCenter = kitStock['cost_center']?.toString().trim() ?? '';
      try {
        final res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/sga/kits/$kitId/preferred-slots'
              '?warehouse_id=$_selectedWarehouse'
              '&cost_center=${Uri.encodeQueryComponent(costCenter)}'
              '&exclude_slot_id=${kitStock['slot_id']}',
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
          _kitPreferred[kitStockId] = list;
          if (list.isNotEmpty && !_kitDestSlot.containsKey(kitStockId)) {
            _kitDestSlot[kitStockId] = list.first;
          }
        });
      } catch (_) {}
    }));
  }

  /// Picker de slot destino del traslado interno (mismo filtro que siempre),
  /// con las preferentes del stock arriba.
  Future<Map?> _pickInternalDestSlot(Map stock, {bool kit = false}) {
    final stockId = stock['id'] as int;
    // El lote de kit lleva su propio centro de coste; el artículo, el del slot.
    final slotCostCenter = kit
        ? (stock['cost_center']?.toString().trim() ?? '')
        : ((stock['slot'] as Map?)?['cost_center']?.toString().trim() ?? '');
    final fetchingSlots = StringBuffer(
        'api/v1/sga/location/slots/list?paginate=15&warehouse_id=$_selectedWarehouse');
    if (slotCostCenter.isNotEmpty) {
      fetchingSlots
          .write('&cost_center=${Uri.encodeQueryComponent(slotCostCenter)}');
    }
    return showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SgaSlotsPickerSheet(
        warehouseId: _selectedWarehouse,
        fetchingSlots: fetchingSlots.toString(),
        excludeSlotId: stock['slot_id'],
        preferredSlots:
            (kit ? _kitPreferred[stockId] : _preferredByStock[stockId]) ??
                const [],
      ),
    );
  }

  /// Fila "Destino" del traslado interno (estilo de la tarjeta de picking).
  Widget _buildInternalDestRow(Map stock, Color primary, {bool kit = false}) {
    final stockId = stock['id'] as int;
    final destMap = kit ? _kitDestSlot : _destSlotByStock;
    final prefMap = kit ? _kitPreferred : _preferredByStock;
    final dest = destMap[stockId];
    final hasDest = dest != null;
    Map? preferred;
    if (dest != null) {
      for (final p in prefMap[stockId] ?? const []) {
        if (p['id'] == dest['id']) {
          preferred = p;
          break;
        }
      }
    }
    final isMain = preferred != null &&
        (preferred['is_main'] == true || preferred['is_main'] == 1);
    final code = dest?['code']?.toString() ?? '';
    final denominacion = dest?['denominacion']?.toString() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: hasDest ? primary.withOpacity(0.04) : Colors.orange.shade50,
        border: Border.all(
            color:
                hasDest ? primary.withOpacity(0.18) : Colors.orange.shade200),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            hasDest ? Icons.location_on : Icons.location_off_outlined,
            size: 16,
            color: hasDest ? primary : Colors.orange.shade600,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasDest
                      ? 'Destino: $code${denominacion.isNotEmpty ? ' · $denominacion' : ''}'
                      : 'Sin ubicación destino',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: hasDest ? primary : Colors.orange.shade700,
                  ),
                ),
                if (preferred != null)
                  Row(
                    children: [
                      Icon(isMain ? Icons.star : Icons.star_border,
                          size: 13, color: Colors.amber.shade700),
                      const SizedBox(width: 3),
                      Text(isMain ? 'Preferente principal' : 'Preferente',
                          style: TextStyle(
                              fontSize: 11, color: Colors.amber.shade800)),
                    ],
                  ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () async {
              final picked = await _pickInternalDestSlot(stock, kit: kit);
              if (picked == null || !mounted) return;
              setState(
                  () => destMap[stockId] = Map<String, dynamic>.from(picked));
            },
            child: Text(
              hasDest ? 'Cambiar' : 'Seleccionar',
              style: TextStyle(
                  fontSize: 12, color: primary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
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
      // Lotes de kit: una orden de traslado por lote en el mismo group_uuid.
      if (_selectedKits.isNotEmpty)
        'kits': _selectedKits.entries
            .map((e) => {'kit_stock_id': e.key, 'quantity': e.value})
            .toList(),
      // `articles` es opcional si van kits (traslado solo de kits).
      if (_selectedQuantities.isNotEmpty)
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
        final kitUnits =
            _selectedKits.values.fold<int>(0, (sum, qty) => sum + qty);
        await _showSuccess(
          title: 'Cross docking creado',
          message: 'La orden pasará a estado Recibido cuando el almacén de '
              'destino confirme la entrega.',
          details: [
            MapEntry('Origen', _warehouseName(_selectedWarehouse)),
            MapEntry('Destino', _warehouseName(_selectedDestWarehouse)),
            MapEntry('Artículos', '$articles'),
            MapEntry('Unidades', '$units'),
            if (kitUnits > 0) MapEntry('Kits', '$kitUnits'),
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
        selectedKitsCount: _selectedKits.length,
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
      selectedKitsCount: _selectedKits.length,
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
      _fetchKitStocks();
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
        _fetchPreferredSlotsInternal();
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
      codeTitle: _tipo == 'interno' ? 'Ubicaciones SGA' : 'Crossdocking SGA',
      goBack: true,
      widgetList: [
        if (_loadingOptions ||
            _loadingStocks ||
            _loadingKits ||
            _loadingSubmit ||
            _loadingDueArticles)
          const LinearProgressIndicator(),

        // ── Type switcher ──────────────────────────────────
        _buildTypeSwitcher(primary),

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
              if (next == 1) {
                _fetchStocks();
                _fetchKitStocks();
              }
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

  /// El consumo por OT o CECO se ha movido a Picking (`sga_picking.dart`).
  Widget _buildTypeSwitcher(Color primary) {
    final types = [
      (
        'interno',
        'Ubicación interna',
        'Mover dentro del almacén',
        Icons.list_alt_outlined
      ),
      ('cross', 'Cross Docking', 'Entre almacenes', Icons.swap_horiz),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          for (var i = 0; i < types.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: _TypeCard(
                title: types[i].$2,
                subtitle: types[i].$3,
                icon: types[i].$4,
                selected: _tipo == types[i].$1,
                primary: primary,
                onTap: () {
                  if (_tipo != types[i].$1) {
                    setState(() => _tipo = types[i].$1);
                    _resetFlow();
                  }
                },
              ),
            ),
          ],
        ],
      ),
    );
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
            items: _buildWarehouseItems(source: _myWarehouses),
            value: _selectedWarehouse,
            onChanged: _myWarehouses.isEmpty ? null : _onWarehouseSelected,
            validator: (v) => v == null ? 'Requerido' : null,
          ),
          if (!_loadingOptions && _myWarehouses.isEmpty)
            const SgaNoWarehouseNotice(),
        ],
      ),
    );
  }

  // ── Step 1: Articles ───────────────────────────────────────────────────────

  /// Con búsqueda o filtro por código se ve todo; si no, plegado.
  bool get _stocksCollapsed =>
      !_showAllStocks && _searchQuery.trim().isEmpty && _articleFilter == null;

  /// Plegado: los 3 primeros y, además, los que ya tienen cantidad elegida
  /// (para no ocultar lo seleccionado).
  List<dynamic> get _visibleStocks {
    final all = _filteredStocks;
    if (!_stocksCollapsed) return all;
    final visible = <dynamic>[];
    for (var i = 0; i < all.length; i++) {
      final id = all[i]['id'];
      if (i < _collapsedCount || _selectedQuantities.containsKey(id)) {
        visible.add(all[i]);
      }
    }
    return visible;
  }

  void _clearSearch() {
    _searchTimer?.cancel();
    setState(() {
      _searchQuery = '';
      _searchCtrl.clear();
      _articleFilter = null;
      _kitFilter = null;
    });
    _fetchStocks();
  }

  /// Lee un QR / código de barras y filtra el listado por el artículo que
  /// devuelve `articles/search-by-code` (mismo endpoint que el buscador por
  /// código del backoffice). Si el código casa con varios, se elige uno.
  Future<void> _scanArticleCode() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const SgaQrScanDialog(),
    );
    if (code == null || code.trim().isEmpty || !mounted) return;

    setState(() => _searchingCode = true);
    List<Map<String, dynamic>> articles = [];
    List<Map<String, dynamic>> kits = [];
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/search-by-code?code=${Uri.encodeComponent(code.trim())}',
        loader: false,
      );
      kits = sgaKitsFromSearchResponse(res);
      final data = res is Map ? res['data'] : res;
      if (data is List) {
        for (final r in data) {
          final a = r is Map ? r['article'] : null;
          if (a is Map && a['id'] != null) {
            final sku = (a['sku_code']?.toString() ?? '')
                .replaceFirst(RegExp(r'^0+'), '');
            final desc = a['short_desc']?.toString() ?? '';
            articles.add({
              'id': a['id'],
              'label': [sku, desc].where((e) => e.isNotEmpty).join(' — '),
            });
          }
        }
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
      return;
    } finally {
      if (mounted) setState(() => _searchingCode = false);
    }
    if (!mounted) return;

    if (articles.isEmpty && kits.isNotEmpty) {
      await _onKitScanned(kits);
      return;
    }

    if (articles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        snackBarFinalError('No se encontró ningún artículo para "$code"'),
      );
      return;
    }

    var chosen = articles.first;
    if (articles.length > 1) {
      final picked = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Varios artículos con ese código'),
          children: articles
              .map((a) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, a),
                    child: Text(a['label']?.toString() ?? ''),
                  ))
              .toList(),
        ),
      );
      if (picked == null || !mounted) return;
      chosen = picked;
    }

    _searchTimer?.cancel();
    setState(() {
      _articleFilter = chosen;
      _kitFilter = null;
      _searchQuery = '';
      _searchCtrl.clear();
    });
    _fetchStocks();
  }

  /// El código leído es de un kit (sin artículo). En cross docking se filtra
  /// el listado por ese kit para elegir sus lotes; en traslado interno se
  /// muestra el kit (receta y stock por hueco) con la opción de reubicarlo.
  Future<void> _onKitScanned(List<Map<String, dynamic>> kits) async {
    var chosen = kits.first;
    if (kits.length > 1) {
      final picked = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Varios kits con ese código'),
          children: kits
              .map((k) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, k),
                    child: Text(_kitLabel((k['kit'] as Map?) ?? {})),
                  ))
              .toList(),
        ),
      );
      if (picked == null || !mounted) return;
      chosen = picked;
    }
    final kit = (chosen['kit'] as Map?) ?? {};
    _searchTimer?.cancel();
    setState(() {
      _kitFilter = {'id': kit['id'], 'label': _kitLabel(kit)};
      _articleFilter = null;
      _searchQuery = '';
      _searchCtrl.clear();
    });
    await _fetchKitStocks();
    if (!mounted) return;
    if (_visibleKitStocks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          'El kit "${_kitLabel(kit)}" no tiene stock en este almacén'));
    }
  }

  String _kitLabel(Map kit) => [
        kit['sku_code']?.toString() ?? '',
        kit['name']?.toString() ?? '',
      ].where((e) => e.isNotEmpty).join(' — ');

  /// Lotes de kit visibles en cross docking: por kit leído, por búsqueda
  /// (nombre, SKU o hueco) o, sin filtro, todos. Un filtro por artículo los
  /// oculta salvo los ya seleccionados.
  List<dynamic> get _visibleKitStocks {
    final q = _searchQuery.trim().toLowerCase();
    return _kitStocks.where((k) {
      final id = k['id'];
      if (_selectedKits.containsKey(id)) return true;
      final kit = (k['kit'] as Map?) ?? {};
      if (_kitFilter != null) {
        return '${k['kit_id'] ?? kit['id']}' == '${_kitFilter!['id']}';
      }
      if (_articleFilter != null) return false;
      if (q.isEmpty) return true;
      final slot = (k['slot'] as Map?) ?? {};
      return [kit['name'], kit['sku_code'], slot['code']]
          .any((v) => (v?.toString().toLowerCase() ?? '').contains(q));
    }).toList();
  }

  Widget _buildKitsSection(Color primary) {
    final kits = _visibleKitStocks;
    if (!_loadingKits && kits.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Row(
            children: [
              Icon(Icons.all_inbox_outlined, size: 16, color: primary),
              const SizedBox(width: 6),
              Text('Kits',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primary)),
              if (_loadingKits) ...[
                const SizedBox(width: 8),
                const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ],
          ),
        ),
        ...kits.map((k) => _buildKitCard(k as Map, primary)),
        if (_kitFilter == null) const Divider(height: 20),
      ],
    );
  }

  Widget _buildKitCard(Map kitStock, Color primary) {
    final kitStockId = kitStock['id'] as int;
    final kit = (kitStock['kit'] as Map?) ?? {};
    final slot = (kitStock['slot'] as Map?) ?? {};
    final extractions = kitStock['extractions'];
    final incomplete = kitStock['is_incomplete'] == true ||
        (extractions is List && extractions.isNotEmpty);
    final stockQty = (kitStock['quantity'] as num?)?.toInt() ?? 0;
    final qty = _selectedKits[kitStockId] ?? 0;
    final isSelected = qty > 0;
    final ctrl = _kitQtyControllers[kitStockId] ??
        TextEditingController(text: qty > 0 ? qty.toString() : '');
    _kitQtyControllers[kitStockId] = ctrl;
    final sku = kit['sku_code']?.toString() ?? '';
    final slotCode = slot['code']?.toString() ?? '';
    final slotDen = slot['denominacion']?.toString() ?? '';

    void setQty(int n) {
      setState(() {
        if (n <= 0) {
          _selectedKits.remove(kitStockId);
          ctrl.clear();
        } else {
          final clamped = SgaLocationUnifiedLogic.clampQuantity(n, stockQty);
          _selectedKits[kitStockId] = clamped;
          if (ctrl.text != clamped.toString()) {
            ctrl.text = clamped.toString();
            ctrl.selection = TextSelection.fromPosition(
              TextPosition(offset: ctrl.text.length),
            );
          }
        }
      });
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: isSelected ? primary : Colors.grey.shade200,
          width: isSelected ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('KIT',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: primary)),
              ),
              if (sku.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(sku,
                    style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey)),
              ],
              const Spacer(),
              if (incomplete) const SgaKitIncompleteBadge(),
            ],
          ),
          const SizedBox(height: 4),
          Text(kit['name']?.toString() ?? '—',
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            '$stockQty disponibles · Slot $slotCode'
            '${slotDen.isNotEmpty ? ' · $slotDen' : ''}',
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Kits',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              const Spacer(),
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
                      onTap: () => setQty(qty - 1),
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
                        onChanged: (v) => setQty(int.tryParse(v) ?? 0),
                      ),
                    ),
                    _QtyBtn(
                      label: '+',
                      enabled: qty < stockQty,
                      primary: primary,
                      onTap: () => setQty(qty + 1),
                    ),
                  ],
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setQty(0),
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
        ],
      ),
    );
  }

  Step _buildStep1(Color primary) {
    final filtered = _visibleStocks;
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
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar artículo',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: _clearSearch,
                    ),
                  IconButton(
                    tooltip: 'Leer QR / código de barras',
                    icon: _searchingCode
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.qr_code_scanner, size: 20),
                    onPressed: _searchingCode ? null : _scanArticleCode,
                  ),
                ],
              ),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              isDense: true,
            ),
            onChanged: (v) {
              setState(() {
                _searchQuery = v;
                // Escribir sustituye al filtro por código.
                _articleFilter = null;
              });
              _searchTimer?.cancel();
              _searchTimer = Timer(const Duration(seconds: 3), () {
                _fetchStocks();
              });
            },
          ),
          const SizedBox(height: 10),

          // Filtro por código leído
          if (_articleFilter != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InputChip(
                avatar: const Icon(Icons.qr_code_2, size: 18),
                label: Text(_articleFilter!['label']?.toString() ?? '',
                    overflow: TextOverflow.ellipsis),
                onDeleted: _clearSearch,
              ),
            ),

          if (_kitFilter != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InputChip(
                avatar: const Icon(Icons.all_inbox_outlined, size: 18),
                label: Text('Kit: ${_kitFilter!['label'] ?? ''}',
                    overflow: TextOverflow.ellipsis),
                onDeleted: _clearSearch,
              ),
            ),

          // Selection badge
          if (_selectedQuantities.isNotEmpty || _selectedKits.isNotEmpty)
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
                      '${_selectedQuantities.length + _selectedKits.length}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _selectedKits.isEmpty
                        ? '${_selectedQuantities.length} artículo(s) seleccionado(s)'
                        : '${_selectedQuantities.length} artículo(s) y '
                            '${_selectedKits.length} lote(s) de kit',
                    style: TextStyle(
                        color: primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),

          // Lotes de kit del almacén (cross docking y ubicación interna).
          _buildKitsSection(primary),

          if (_kitFilter != null)
            const SizedBox.shrink()
          else if (_loadingStocks)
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

          // Plegado: desplegar el resto del listado.
          if (_kitFilter == null &&
              !_loadingStocks &&
              _stocksCollapsed &&
              _filteredStocks.length > filtered.length)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => setState(() => _showAllStocks = true),
                  icon: const Icon(Icons.expand_more, size: 18),
                  label: Text('Mostrar todos ($_totalStocks)'),
                ),
              ),
            ),
          if (_kitFilter == null &&
              !_loadingStocks &&
              _showAllStocks &&
              _searchQuery.trim().isEmpty &&
              _articleFilter == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => setState(() => _showAllStocks = false),
                  icon: const Icon(Icons.expand_less, size: 18),
                  label: const Text('Mostrar menos'),
                ),
              ),
            ),
          if (_kitFilter == null &&
              _hasMore &&
              !_loadingStocks &&
              !_stocksCollapsed)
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
    final selectedKitStocks = _kitStocks
        .whereType<Map>()
        .where((k) => _selectedKits.containsKey(k['id'] as int))
        .toList();

    if (selectedStocks.isEmpty && selectedKitStocks.isEmpty) {
      return const Text('Sin artículos seleccionados');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...selectedStocks.map((stock) {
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
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade600)),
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
                          _SlotChip(
                              label: 'Profundidad', value: slotProfundidad),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                _buildInternalDestRow(stock, primary),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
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
                        // Con destino ya elegido (o preferente) se guarda
                        // directamente; si no, se elige y se guarda.
                        final slot = _destSlotByStock[stockId] ??
                            await _pickInternalDestSlot(stock);
                        if (slot == null || !mounted) return;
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
        }),
        ...selectedKitStocks.map((k) => _buildInternalKitItem(k, primary)),
      ],
    );
  }

  /// Tarjeta del paso 3 de ubicación interna para un lote de kit: misma
  /// estructura que la de un artículo (código, nombre, disponible, slot origen,
  /// destino con preferentes, cantidad y Guardar).
  Widget _buildInternalKitItem(Map kitStock, Color primary) {
    final kitStockId = kitStock['id'] as int;
    final kit = (kitStock['kit'] as Map?) ?? {};
    final slot = kitStock['slot'] as Map?;
    final extractions = kitStock['extractions'];
    final incomplete = kitStock['is_incomplete'] == true ||
        (extractions is List && extractions.isNotEmpty);
    final name = kit['name']?.toString() ?? '';
    final sku = kit['sku_code']?.toString() ?? '';
    final slotCode = slot?['code']?.toString() ?? '';
    final slotDenominacion = slot?['denominacion']?.toString() ?? '';
    final slotNave = slot?['nave']?.toString() ?? '';
    final slotPasillo = slot?['pasillo']?.toString() ?? '';
    final slotAltura = slot?['altura']?.toString() ?? '';
    final slotProfundidad = slot?['profundidad']?.toString() ?? '';
    final saved = _selectedKits[kitStockId] ?? 0;
    final ctrl = _kitStep3Ctrls[kitStockId] ??
        TextEditingController(text: saved.toString());
    _kitStep3Ctrls[kitStockId] = ctrl;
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
          Row(
            children: [
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('KIT',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: primary)),
              ),
              if (sku.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    sku,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (incomplete) const SgaKitIncompleteBadge(),
            ],
          ),
          Text(name,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          Text('Disponible: $saved',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const SizedBox(height: 8),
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
          _buildInternalDestRow(kitStock, primary, kit: true),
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
                      setState(() => _selectedKits[kitStockId] = n);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: () async {
                  final dest = _kitDestSlot[kitStockId] ??
                      await _pickInternalDestSlot(kitStock, kit: true);
                  if (dest == null || !mounted) return;
                  await _handleSubmitInternalKit(
                    quantity: ctrl.text,
                    kitStock: kitStock,
                    saved: saved,
                    destSlot: dest,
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
    for (final k in _kitStocks) {
      final qty = _selectedKits[k['id']];
      if (qty == null || qty <= 0) continue;
      final kit = (k['kit'] as Map?) ?? {};
      selectedArticles.add({
        'code': kit['sku_code']?.toString() ?? '',
        'desc': 'Kit: ${kit['name'] ?? ''}',
        'qty': qty,
      });
    }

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
