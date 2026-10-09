import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';

class SgaKitAssembleSheet extends StatefulWidget {
  final Map kit;
  // Si se pasa (p.ej. desde un kit stock existente) se pre-selecciona el almacén
  final dynamic warehouseId;

  const SgaKitAssembleSheet({
    super.key,
    required this.kit,
    this.warehouseId,
  });

  @override
  State<SgaKitAssembleSheet> createState() => _SgaKitAssembleSheetState();
}

class _SgaKitAssembleSheetState extends State<SgaKitAssembleSheet> {
  // ── Almacén ───────────────────────────────────────────────
  bool _loadingWarehouses = false;
  List<dynamic> _warehouses = [];
  dynamic _selectedWarehouseId;

  // ── Disponibilidad ────────────────────────────────────────
  bool _loadingAvailability = false;
  bool _saving = false;
  Map? _availability;
  int _quantity = 1;
  Map? _destSlot;

  // sources[articleId] = [{ 'slot_id': dynamic, 'quantity': num }]
  final Map<dynamic, List<Map<String, dynamic>>> _sources = {};

  @override
  void initState() {
    super.initState();
    _selectedWarehouseId = widget.warehouseId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _fetchWarehouses();
      if (_selectedWarehouseId != null) _loadAvailability();
    });
  }

  // ── Almacenes ─────────────────────────────────────────────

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
        setState(() => _warehouses = data is List ? data : []);
        final id = sgaDefaultWarehouseId(_warehouses, _selectedWarehouseId);
        if (id != _selectedWarehouseId) _onWarehouseChange(id);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingWarehouses = false);
    }
  }

  void _onWarehouseChange(dynamic warehouseId) {
    setState(() {
      _selectedWarehouseId = warehouseId;
      _availability = null;
      _sources.clear();
      _destSlot = null;
      _quantity = 1;
    });
    if (warehouseId != null) _loadAvailability();
  }

  // ── Disponibilidad ────────────────────────────────────────

  Future<void> _loadAvailability() async {
    if (_selectedWarehouseId == null) return;
    setState(() => _loadingAvailability = true);
    try {
      final resp = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/kits/${widget.kit['id']}/availability?warehouse_id=$_selectedWarehouseId',
        loader: false,
      );
      final avail = resp is Map ? (resp['data'] ?? resp) : null;
      if (mounted) {
        setState(() {
          _availability = avail is Map ? avail : null;
          _initSources();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _availability = null);
    } finally {
      if (mounted) setState(() => _loadingAvailability = false);
    }
  }

  void _initSources() {
    _sources.clear();
    for (final comp in _components) {
      final slots = (comp['slots'] as List?) ?? [];
      final firstSlot = slots.isNotEmpty ? slots[0] as Map : null;
      final req = ((comp['required_per_kit'] as num?) ?? 0) * _quantity;
      final initQty = firstSlot != null
          ? (req > (firstSlot['quantity'] as num? ?? 0)
              ? firstSlot['quantity']
              : req)
          : 0;
      _sources[comp['article_id']] = [
        {'slot_id': firstSlot?['slot_id'], 'quantity': initQty},
      ];
    }
  }

  // ── Getters ───────────────────────────────────────────────

  List<dynamic> get _components =>
      (_availability?['components'] as List?) ?? [];

  int get _maxAssemblable =>
      (_availability?['max_assemblable'] as num?)?.toInt() ?? 0;

  String get _feasibility => _availability?['feasibility'] as String? ?? 'none';

  double _sourceTotal(Map comp) {
    final rows = _sources[comp['article_id']] ?? [];
    return rows.fold(0.0, (s, r) => s + ((r['quantity'] as num?) ?? 0));
  }

  double _requiredTotal(Map comp) =>
      (((comp['required_per_kit'] as num?) ?? 0) * _quantity).toDouble();

  bool _isSourceComplete(Map comp) =>
      (_sourceTotal(comp) - _requiredTotal(comp)).abs() < 0.001;

  // ── Lógica de sources ─────────────────────────────────────

  void _onQuantityChanged(int newQty) {
    setState(() {
      _quantity = newQty;
      for (final comp in _components) {
        final rows = _sources[comp['article_id']];
        if (rows == null || rows.isEmpty) continue;
        if (rows.length == 1) {
          final slotId = rows[0]['slot_id'];
          final slots = (comp['slots'] as List?) ?? [];
          final slot = slots
              .cast<Map>()
              .where((s) => s['slot_id'] == slotId)
              .firstOrNull;
          final max = (slot?['quantity'] as num?)?.toDouble();
          final required = _requiredTotal(comp);
          rows[0]['quantity'] =
              max != null ? (required > max ? max : required) : required;
        }
      }
    });
  }

  void _addSource(dynamic articleId) => setState(
      () => _sources[articleId]?.add({'slot_id': null, 'quantity': 0}));

  void _removeSource(dynamic articleId, int idx) =>
      setState(() => _sources[articleId]?.removeAt(idx));

  bool _isSlotTaken(dynamic articleId, int currentIdx, dynamic slotId) {
    if (slotId == null) return false;
    return (_sources[articleId] ?? [])
        .asMap()
        .entries
        .any((e) => e.key != currentIdx && e.value['slot_id'] == slotId);
  }

  // ── Slot destino ──────────────────────────────────────────

  Future<void> _pickDestSlot() async {
    final baseUrl =
        'api/v1/sga/location/slots/list?paginate=15&exclude_kit_forbidden=1'
        '${_selectedWarehouseId != null ? '&warehouse_id=$_selectedWarehouseId' : ''}';
    final slot = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: _selectedWarehouseId,
        fetchingSlots: baseUrl,
      ),
    );
    if (slot != null && mounted) setState(() => _destSlot = slot);
  }

  // ── Submit ────────────────────────────────────────────────

  Future<void> _submit() async {
    if (_quantity <= 0 || _destSlot == null || _selectedWarehouseId == null)
      return;

    final sources = <Map>[];
    for (final comp in _components) {
      if (!_isSourceComplete(comp as Map)) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            'La cantidad de "${comp['article_name']}" no coincide con lo requerido'));
        return;
      }
      final rows = _sources[comp['article_id']] ?? [];
      if (rows.any((r) => r['slot_id'] == null)) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            'Selecciona un slot para cada fila de "${comp['article_name']}"'));
        return;
      }
      for (final r in rows) {
        sources.add({
          'article_id': comp['article_id'],
          'slot_id': r['slot_id'],
          'quantity': r['quantity'],
        });
      }
    }

    setState(() => _saving = true);
    try {
      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/assemble',
        jsonData: {
          'kit_id': widget.kit['id'],
          'sources': sources,
          'dest_slot_id': _destSlot!['id'],
          'quantity': _quantity,
          'warehouse_id': _selectedWarehouseId,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Kit ensamblado correctamente'));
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

  // ── Build ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;
    return SizedBox(
      height: screenH * 0.92,
      child: Column(
        children: [
          _buildHero(),
          Expanded(child: _buildBody()),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildHero() {
    final kitName = widget.kit['name']?.toString() ?? '—';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        gradient:
            LinearGradient(colors: [Color(0xFF00695C), Color(0xFF26A69A)]),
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
            child: const Icon(Icons.inventory_2_outlined,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ENSAMBLAR KIT',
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
              ],
            ),
          ),
          if (!_loadingAvailability && _availability != null)
            _FeasibilityBadge(
                feasibility: _feasibility, maxAssemblable: _maxAssemblable),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSection00(),
          if (_selectedWarehouseId != null) ...[
            _buildSection01(),
            _buildSection02(),
            _buildSection03(),
          ],
        ],
      ),
    );
  }

  // 00 · ALMACÉN
  Widget _buildSection00() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
              num: '00', title: '¿En qué almacén vas a ensamblar el kit?'),
          DropdownButtonFormField<dynamic>(
            value: _selectedWarehouseId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Almacén *',
              hintText: 'Selecciona un almacén…',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
              suffixIcon: _loadingWarehouses
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2)))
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
            onChanged: _warehouses.isEmpty ? null : _onWarehouseChange,
          ),
          if (!_loadingWarehouses && _warehouses.isEmpty)
            const SgaNoWarehouseNotice(),
          const SizedBox(height: 6),
          const Text(
            'Los componentes y el slot destino deben pertenecer a este almacén',
            style: TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  // 01 · RESUMEN
  Widget _buildSection01() {
    if (_loadingAvailability) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_availability == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(num: '01', title: 'Disponibilidad de stock'),
          if (_maxAssemblable > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                border: Border.all(color: const Color(0xFFC8E6C9)),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.check_circle_outline,
                    size: 13, color: Color(0xFF2E7D32)),
                const SizedBox(width: 4),
                Text('Hasta $_maxAssemblable kit(s) posibles',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF2E7D32))),
              ]),
            ),
          if (_feasibility == 'none')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _AlertBanner(
                  message: 'No hay stock suficiente para armar ningún kit.',
                  color: Colors.red),
            )
          else if (_feasibility == 'partial')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _AlertBanner(
                  message: 'Stock parcial — no alcanza para un kit completo.',
                  color: Colors.orange),
            ),
        ],
      ),
    );
  }

  // 02 · COMPONENTES
  Widget _buildSection02() {
    if (_availability == null || _loadingAvailability)
      return const SizedBox.shrink();

    return Container(
      color: const Color(0xFFFAFBFC),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: _SectionHeader(
                    num: '02',
                    title: 'Selecciona el slot de origen de cada artículo'),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 120,
                child: TextField(
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  controller: TextEditingController(text: '$_quantity'),
                  decoration: InputDecoration(
                    labelText: 'Uds.',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    isDense: true,
                    errorText: _quantity <= 0
                        ? '> 0'
                        : (_maxAssemblable > 0 && _quantity > _maxAssemblable
                            ? 'Máx. $_maxAssemblable'
                            : null),
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    if (n != null && n > 0) _onQuantityChanged(n);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._components.map((comp) => _ComponentRow(
                comp: comp as Map,
                rows: _sources[comp['article_id']] ?? [],
                quantity: _quantity,
                onAddSource: () => _addSource(comp['article_id']),
                onRemoveSource: (i) => _removeSource(comp['article_id'], i),
                isSlotTaken: (i, slotId) =>
                    _isSlotTaken(comp['article_id'], i, slotId),
                onChanged: () => setState(() {}),
                sourceTotal: _sourceTotal(comp),
                requiredTotal: _requiredTotal(comp),
              )),
        ],
      ),
    );
  }

  // 03 · DESTINO
  Widget _buildSection03() {
    if (_availability == null || _loadingAvailability)
      return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
              num: '03', title: '¿Dónde se depositará el kit ensamblado?'),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _pickDestSlot,
              icon: const Icon(Icons.location_on_outlined, size: 18),
              label: Text(
                _destSlot != null
                    ? 'Destino: ${_destSlot!['code'] ?? '—'}'
                    : 'Seleccionar slot destino',
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text('Puede ser el mismo slot que el origen',
              style: TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    final canSubmit = !_saving &&
        !_loadingAvailability &&
        _availability != null &&
        _feasibility != 'none' &&
        _destSlot != null &&
        _quantity > 0 &&
        _selectedWarehouseId != null;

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
                : const Icon(Icons.check, size: 16),
            label: const Text('Ensamblar Kit'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00695C),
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
      padding: const EdgeInsets.only(bottom: 12),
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
        ],
      ),
    );
  }
}

class _FeasibilityBadge extends StatelessWidget {
  final String feasibility;
  final int maxAssemblable;

  const _FeasibilityBadge(
      {required this.feasibility, required this.maxAssemblable});

  @override
  Widget build(BuildContext context) {
    Color bg;
    String label;
    switch (feasibility) {
      case 'full':
        bg = Colors.white.withOpacity(0.22);
        label = '$maxAssemblable kit(s) posibles';
        break;
      case 'partial':
        bg = Colors.orange.withOpacity(0.35);
        label = 'Stock parcial';
        break;
      default:
        bg = Colors.red.withOpacity(0.35);
        label = 'Sin stock';
    }
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white24)),
      child: Text(label,
          style: const TextStyle(
              fontSize: 11, color: Colors.white, fontWeight: FontWeight.w500)),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  final String message;
  final Color color;

  const _AlertBanner({required this.message, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        border: Border.all(color: color.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_outlined, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
              child: Text(message,
                  style:
                      TextStyle(fontSize: 12, color: color.withOpacity(0.9)))),
        ],
      ),
    );
  }
}

class _ComponentRow extends StatelessWidget {
  final Map comp;
  final List<Map<String, dynamic>> rows;
  final int quantity;
  final VoidCallback onAddSource;
  final void Function(int) onRemoveSource;
  final bool Function(int, dynamic) isSlotTaken;
  final VoidCallback onChanged;
  final double sourceTotal;
  final double requiredTotal;

  const _ComponentRow({
    required this.comp,
    required this.rows,
    required this.quantity,
    required this.onAddSource,
    required this.onRemoveSource,
    required this.isSlotTaken,
    required this.onChanged,
    required this.sourceTotal,
    required this.requiredTotal,
  });

  List<dynamic> get _slots => (comp['slots'] as List?) ?? [];

  Color get _totalColor {
    if ((sourceTotal - requiredTotal).abs() < 0.001)
      return const Color(0xFF00695C);
    if (sourceTotal > 0) return Colors.orange;
    return Colors.grey;
  }

  IconData get _totalIcon {
    if ((sourceTotal - requiredTotal).abs() < 0.001) return Icons.check_circle;
    if (sourceTotal > 0) return Icons.warning_amber;
    return Icons.radio_button_unchecked;
  }

  @override
  Widget build(BuildContext context) {
    final name = comp['article_name']?.toString() ?? '—';
    final sku = comp['article_sku']?.toString() ?? '';
    final totalStock = comp['total_stock'];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE8EDF3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis),
                    if (sku.isNotEmpty)
                      Text(sku,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.deepOrange)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text('necesitas',
                      style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                  Text(requiredTotal.toStringAsFixed(0),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text('disponibles',
                      style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _stockChipColor(totalStock),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text('$totalStock',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text('tomar de',
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF94A3B8))),
          const SizedBox(height: 6),
          ...List.generate(rows.length, (i) {
            final row = rows[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<dynamic>(
                      value: row['slot_id'],
                      isExpanded: true,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        isDense: true,
                      ),
                      hint: Text(_slots.isEmpty ? 'Sin stock' : 'Slot…',
                          style: const TextStyle(fontSize: 12)),
                      items: _slots
                          .cast<Map>()
                          .where((s) =>
                              !isSlotTaken(i, s['slot_id']) ||
                              s['slot_id'] == row['slot_id'])
                          .map((s) => DropdownMenuItem<dynamic>(
                                value: s['slot_id'],
                                child: Text(
                                  '${s['slot_code']} — ${s['quantity']} uds.',
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: _slots.isEmpty
                          ? null
                          : (v) {
                              row['slot_id'] = v;
                              final slot = _slots
                                  .cast<Map>()
                                  .where((s) => s['slot_id'] == v)
                                  .firstOrNull;
                              if (slot != null) {
                                final max =
                                    (slot['quantity'] as num).toDouble();
                                row['quantity'] =
                                    requiredTotal > max ? max : requiredTotal;
                              }
                              onChanged();
                            },
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 72,
                    child: TextFormField(
                      initialValue: '${row['quantity'] ?? 0}',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        isDense: true,
                        hintText: 'Cant.',
                        hintStyle: const TextStyle(fontSize: 11),
                      ),
                      style: const TextStyle(fontSize: 12),
                      onChanged: (v) {
                        row['quantity'] = double.tryParse(v) ?? 0;
                        onChanged();
                      },
                    ),
                  ),
                  if (rows.length > 1)
                    IconButton(
                      icon:
                          const Icon(Icons.close, size: 16, color: Colors.red),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => onRemoveSource(i),
                    ),
                ],
              ),
            );
          }),
          Row(
            children: [
              Icon(_totalIcon, size: 12, color: _totalColor),
              const SizedBox(width: 4),
              Text(
                '${sourceTotal.toStringAsFixed(2)} / ${requiredTotal.toStringAsFixed(2)} uds.',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _totalColor),
              ),
            ],
          ),
          if (_slots.length > 1)
            TextButton.icon(
              onPressed: onAddSource,
              icon: const Icon(Icons.add, size: 12),
              label: const Text('Otro slot', style: TextStyle(fontSize: 12)),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF00695C),
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
        ],
      ),
    );
  }

  Color _stockChipColor(dynamic total) {
    final t = (total as num?)?.toDouble() ?? 0;
    if (t >= requiredTotal) return const Color(0xFFB2DFDB);
    if (t > 0) return const Color(0xFFFFE0B2);
    return const Color(0xFFFFCDD2);
  }
}
