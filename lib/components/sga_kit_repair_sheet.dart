import 'package:flutter/material.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaKitRepairSheet extends StatefulWidget {
  final Map kitStock;

  const SgaKitRepairSheet({super.key, required this.kitStock});

  @override
  State<SgaKitRepairSheet> createState() => _SgaKitRepairSheetState();
}

class _SgaKitRepairSheetState extends State<SgaKitRepairSheet> {
  bool _saving = false;
  bool _loadingSlots = false;

  // IDs de extracciones seleccionadas
  List<dynamic> _selected = [];

  // sourceSlots[extraction_id] = slot_id
  Map<dynamic, dynamic> _sourceSlots = {};

  // slotsByArticle[article_id] = [{ id, code, denominacion, available_qty }]
  Map<dynamic, List<Map<String, dynamic>>> _slotsByArticle = {};

  List<dynamic> get _extractions =>
      (widget.kitStock['extractions'] as List?) ?? [];

  List<dynamic> get _selectedExtractions =>
      _extractions.where((e) => _selected.contains(e['id'])).toList();

  @override
  void initState() {
    super.initState();
    // Pre-seleccionar slot original de cada extracción
    for (final e in _extractions) {
      _sourceSlots[e['id']] = e['dest_slot_id'];
    }
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _loadSlotsForExtractions());
  }

  // ── Carga de slots por artículo ────────────────────────────

  Future<void> _loadSlotsForExtractions() async {
    if (_extractions.isEmpty) return;
    setState(() => _loadingSlots = true);

    final warehouseId = (widget.kitStock['slot'] as Map?)?['warehouse_id'];
    final articleIds =
        _extractions.map((e) => e['article_id']).toSet().toList();

    try {
      await Future.wait(articleIds.map((articleId) async {
        try {
          final resp = await GetHttpClientCustom().getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/sga/location/slots/stock/list'
                '?isList=true&paginate=999&article_id=$articleId'
                '&only_with_stock=1'
                '&include_quarantine=false'
                '&include_crossdocking=false'
                '&include_returns=false'
                '${warehouseId != null ? '&warehouse_id=$warehouseId' : ''}',
          );
          final raw = resp is Map ? (resp['data'] ?? resp) : resp;
          final List stocks = raw is Map && raw['data'] is List
              ? raw['data']
              : (raw is List ? raw : []);

          final slots = stocks.cast<Map>().map((s) {
            final slot = (s['slot'] as Map?) ?? {};
            return <String, dynamic>{
              'id': slot['id'] ?? s['slot_id'],
              'code':
                  slot['code']?.toString() ?? s['slot_code']?.toString() ?? '—',
              'denominacion': slot['denominacion']?.toString() ?? '',
              'available_qty': s['quantity'],
            };
          }).toList();

          // Añadir el slot original si no está en la lista
          for (final ext in _extractions) {
            if (ext['article_id'] != articleId) continue;
            final destSlot = (ext['dest_slot'] as Map?);
            if (destSlot == null) continue;
            final destId = ext['dest_slot_id'];
            if (!slots.any((s) => s['id'] == destId)) {
              slots.add({
                'id': destId,
                'code': destSlot['code']?.toString() ?? '—',
                'denominacion': destSlot['denominacion']?.toString() ?? '',
                'available_qty': 0,
              });
            }
          }

          if (mounted) {
            setState(() => _slotsByArticle[articleId] = slots);
          }
        } catch (_) {}
      }));
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  // ── Selección ──────────────────────────────────────────────

  void _toggleSelection(dynamic id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
  }

  void _selectAll() =>
      setState(() => _selected = _extractions.map((e) => e['id']).toList());

  void _clearSelection() => setState(() => _selected = []);

  // ── Submit ─────────────────────────────────────────────────

  Future<void> _submit() async {
    if (_selected.isEmpty) return;

    final missing = _selected.where((id) => _sourceSlots[id] == null).toList();
    if (missing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          'Selecciona el slot de origen para todas las extracciones marcadas'));
      return;
    }

    setState(() => _saving = true);
    try {
      final sourceSlots = <String, dynamic>{};
      for (final id in _selected) {
        sourceSlots['$id'] = _sourceSlots[id];
      }

      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/kits/stock/repair',
        jsonData: {
          'kit_stock_id': widget.kitStock['id'],
          'extraction_ids': _selected,
          'source_slots': sourceSlots,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Kit reparado correctamente'));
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

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.88,
      child: Column(
        children: [
          _buildHero(kitName),
          Expanded(child: _buildBody()),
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
            child:
                const Icon(Icons.build_outlined, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('REPARAR KIT',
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
                const Text(
                    'Devuelve artículos extraídos al kit para completarlo',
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

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          _buildExtractionSection(),
          if (_selected.isNotEmpty) _buildSummarySection(),
        ],
      ),
    );
  }

  Widget _buildExtractionSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEF2F7)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHead(
              num: 'EXTRACCIONES REGISTRADAS',
              title: 'Selecciona las extracciones a revertir'),
          if (_extractions.isEmpty)
            const Text('No hay extracciones registradas en este kit.',
                style: TextStyle(fontSize: 12, color: Colors.grey))
          else ...[
            ..._extractions.map((ext) => _ExtractionRow(
                  ext: ext as Map,
                  isSelected: _selected.contains(ext['id']),
                  sourceSlotId: _sourceSlots[ext['id']],
                  slots: _slotsByArticle[ext['article_id']] ?? [],
                  loadingSlots: _loadingSlots,
                  onTap: () => _toggleSelection(ext['id']),
                  onSlotChanged: (slotId) {
                    setState(() => _sourceSlots[ext['id']] = slotId);
                  },
                )),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _selectAll,
                  icon: const Icon(Icons.done_all, size: 14),
                  label: const Text('Seleccionar todos',
                      style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF00796B),
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 16),
                TextButton(
                  onPressed: _clearSelection,
                  child: const Text('Limpiar', style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummarySection() {
    return Container(
      color: const Color(0xFFFAFBFC),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHead(
              num: 'RESUMEN', title: 'Artículos que volverán al kit'),
          ..._selectedExtractions.map((ext) {
            final article = (ext['article'] as Map?) ?? {};
            final name =
                article['short_desc']?.toString() ?? '#${ext['article_id']}';
            final qty = ext['quantity'];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.arrow_back,
                      size: 14, color: Color(0xFF00796B)),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(name,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis)),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB2DFDB),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text('$qty uds.',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700)),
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
            onPressed: (!_saving && _selected.isNotEmpty) ? _submit : null,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.build, size: 16),
            label: const Text('Reparar kit'),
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

class _SectionHead extends StatelessWidget {
  final String num;
  final String title;

  const _SectionHead({required this.num, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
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
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          const SizedBox(height: 6),
          const Divider(color: Color(0xFFE2E8F0)),
        ],
      ),
    );
  }
}

class _ExtractionRow extends StatelessWidget {
  final Map ext;
  final bool isSelected;
  final dynamic sourceSlotId;
  final List<Map<String, dynamic>> slots;
  final bool loadingSlots;
  final VoidCallback onTap;
  final void Function(dynamic) onSlotChanged;

  const _ExtractionRow({
    required this.ext,
    required this.isSelected,
    required this.sourceSlotId,
    required this.slots,
    required this.loadingSlots,
    required this.onTap,
    required this.onSlotChanged,
  });

  @override
  Widget build(BuildContext context) {
    final article = (ext['article'] as Map?) ?? {};
    final name = article['short_desc']?.toString() ?? '#${ext['article_id']}';
    final sku = article['sku_code']?.toString() ?? '';
    final qty = ext['quantity'];

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F5E9) : Colors.white,
          border: Border.all(
            color:
                isSelected ? const Color(0xFF00796B) : const Color(0xFFE8EDF3),
            width: isSelected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Checkbox
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 10),
              child: Icon(
                isSelected ? Icons.check_box : Icons.check_box_outline_blank,
                size: 20,
                color:
                    isSelected ? const Color(0xFF00796B) : Colors.grey.shade400,
              ),
            ),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.inventory_2_outlined,
                          size: 13, color: Colors.blueGrey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(name,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis),
                      ),
                      if (sku.isNotEmpty)
                        Text(sku,
                            style: const TextStyle(
                                fontSize: 10.5, color: Color(0xFFE65100))),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('$qty uds.',
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Slot selector
                  Row(
                    children: [
                      const Icon(Icons.arrow_back_outlined,
                          size: 11, color: Color(0xFF00796B)),
                      const SizedBox(width: 4),
                      const Text('Tomar de slot:',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF00796B))),
                    ],
                  ),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () {}, // Detener propagación al row
                    child: DropdownButtonFormField<dynamic>(
                      value: sourceSlotId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        isDense: true,
                        hintText: loadingSlots
                            ? 'Cargando slots…'
                            : 'Selecciona un slot',
                        hintStyle:
                            const TextStyle(fontSize: 12, color: Colors.grey),
                        suffixIcon: loadingSlots
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2)))
                            : null,
                      ),
                      items: slots
                          .map((s) => DropdownMenuItem<dynamic>(
                                value: s['id'],
                                child: Row(
                                  children: [
                                    const Icon(Icons.location_on_outlined,
                                        size: 13, color: Colors.indigo),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        s['denominacion']?.isNotEmpty == true
                                            ? '${s['code']} — ${s['denominacion']}'
                                            : s['code'],
                                        style: const TextStyle(fontSize: 12),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.only(left: 6),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFB2DFDB),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: Text('${s['available_qty']} uds.',
                                          style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700)),
                                    ),
                                  ],
                                ),
                              ))
                          .toList(),
                      onChanged: (v) => onSlotChanged(v),
                    ),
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
