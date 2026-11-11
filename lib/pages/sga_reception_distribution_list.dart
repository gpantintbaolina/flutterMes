/// Pantalla "Distribuir recepciones" (SPEC-057).
///
/// Lista las líneas de recepción con cantidad pendiente de distribuir desde
/// la zona de recepción común hacia un slot final asociado a un centro de
/// coste. Cada línea se distribuye en su propia pantalla
/// ([SgaReceptionDistributionDetail]), pudiendo repartirse en varias
/// llamadas parciales.
///
/// Igual que la web, se pueden seleccionar varias líneas para imprimir sus
/// etiquetas juntas y guardarlas en slot o trasladarlas a otro almacén en
/// lote ([SgaReceptionBulkDistributionSheet]).
library;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/sga_article_providers_sheet.dart';
import 'package:flutter_application_1/components/sga_qr_label_printer.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';
import 'package:flutter_application_1/pages/sga_article_providers_logic.dart';
import 'package:flutter_application_1/pages/sga_reception_bulk_distribution_logic.dart';
import 'package:flutter_application_1/pages/sga_reception_bulk_distribution_sheet.dart';
import 'package:flutter_application_1/pages/sga_reception_distribution_detail.dart';
import 'package:flutter_application_1/pages/sga_reception_distribution_logic.dart';

class SgaReceptionDistributionList extends StatefulWidget {
  const SgaReceptionDistributionList({super.key});

  @override
  State<SgaReceptionDistributionList> createState() =>
      _SgaReceptionDistributionListState();
}

class _SgaReceptionDistributionListState
    extends State<SgaReceptionDistributionList> {
  List<dynamic> _warehouseOptions = [];
  dynamic _selectedWarehouse;
  final TextEditingController _costCenterController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  bool _loadingOptions = false;
  bool _loadingLines = false;
  List<Map<String, dynamic>> _lines = [];
  final Set<dynamic> _printedLineIds = {};

  /// Líneas seleccionadas para las acciones en lote (por id).
  final Set<dynamic> _selectedIds = {};

  /// URL de la foto principal por `article_id` (`null` = el artículo no
  /// tiene fotos). Varias líneas pueden compartir artículo: se pide una vez.
  final Map<dynamic, String?> _mainPhotoByArticle = {};
  final Set<dynamic> _mainPhotoLoading = {};

  @override
  void initState() {
    super.initState();
    // Las líneas se piden solo cuando ya hay un almacén permitido elegido
    // (lo hace _fetchWarehouseOptions): pedirlas antes las traía de todos.
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _fetchWarehouseOptions());
  }

  @override
  void dispose() {
    _costCenterController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchWarehouseOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
        loader: false,
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      final id = sgaDefaultWarehouseId(data, _selectedWarehouse);
      setState(() {
        _warehouseOptions = data;
        _selectedWarehouse = id;
      });
      _fetchPending();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  Future<void> _fetchPending() async {
    // Sin almacén permitido no se pide nada: nunca se listan líneas de todos.
    if (_selectedWarehouse == null) {
      setState(() => _lines = []);
      return;
    }
    setState(() => _loadingLines = true);
    try {
      // mine=1: el backend limita a los almacenes del usuario.
      final buf = StringBuffer(
          'api/v1/sga/albaran/receptions/lines/pending-distribution?paginate=50&mine=1'
          '&warehouse_id=$_selectedWarehouse');
      final costCenter = _costCenterController.text.trim();
      if (costCenter.isNotEmpty) {
        buf.write('&cost_center=${Uri.encodeQueryComponent(costCenter)}');
      }
      final search = _searchController.text.trim();
      if (search.isNotEmpty) {
        buf.write('&search=${Uri.encodeQueryComponent(search)}');
      }
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: buf.toString(),
        loader: false,
      );
      final raw = (res is Map && res['data'] != null) ? res['data'] : res;
      setState(() {
        _lines = SgaReceptionDistributionLogic.parseLines(raw);
        // La selección se pierde al recargar (como en la web).
        _selectedIds.clear();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('Error al cargar líneas pendientes'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingLines = false);
    }
  }

  List<DropdownMenuItem> _buildWarehouseItems() {
    final seen = <dynamic>{};
    return _warehouseOptions
        .map((o) {
          dynamic val;
          String label;
          if (o is Map) {
            val = o['id'] ?? o['value'] ?? o['code'] ?? o;
            label =
                (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
                    .toString();
          } else {
            val = o;
            label = o.toString();
          }
          if (seen.contains(val)) return null;
          seen.add(val);
          return DropdownMenuItem(value: val, child: Text(label));
        })
        .whereType<DropdownMenuItem>()
        .toList();
  }

  /// Pide las fotos del artículo y se queda con la principal. Si falla no
  /// se cachea, para reintentar en la siguiente recarga.
  Future<void> _loadMainPhoto(dynamic articleId) async {
    if (articleId == null ||
        _mainPhotoByArticle.containsKey(articleId) ||
        !_mainPhotoLoading.add(articleId)) {
      return;
    }
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: SgaArticleProvidersLogic.referenceImagesUrl(articleId,
            nowMs: DateTime.now().millisecondsSinceEpoch),
        loader: false,
      );
      if (!mounted) return;
      final main = SgaArticleProvidersLogic.mainPhoto(
          SgaArticleProvidersLogic.parseList(res));
      setState(() => _mainPhotoByArticle[articleId] =
          SgaArticleProvidersLogic.resolveImageUrl(
              main?['path'], urlDoc(url: '', context: context)));
    } catch (_) {
    } finally {
      _mainPhotoLoading.remove(articleId);
    }
  }

  /// Tras cerrar la ficha de fotos se vuelve a pedir la principal: puede
  /// haber cambiado, haberse borrado o ser la primera subida.
  Future<void> _openPhotos(Map<String, dynamic> line) async {
    await SgaArticleProvidersSheet.show(context, line);
    if (!mounted) return;
    final articleId = SgaArticleProvidersLogic.articleId(line);
    setState(() => _mainPhotoByArticle.remove(articleId));
    _loadMainPhoto(articleId);
  }

  Widget _mainPhotoThumb(Map<String, dynamic> line) {
    final articleId = SgaArticleProvidersLogic.articleId(line);
    if (articleId != null && !_mainPhotoByArticle.containsKey(articleId)) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loadMainPhoto(articleId));
    }
    final url = _mainPhotoByArticle[articleId];
    Widget placeholder(IconData icon) => Container(
          color: Colors.grey.shade100,
          child: Icon(icon, color: Colors.grey.shade400, size: 26),
        );
    return GestureDetector(
      onTap: () => _openPhotos(line),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 64,
          height: 64,
          child: url == null
              ? placeholder(Icons.image_outlined)
              : Image.network(url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      placeholder(Icons.broken_image_outlined)),
        ),
      ),
    );
  }

  /// Con [isReturn] abre el formulario en modo "devolver a proveedor". Igual
  /// que en la web, devolver no exige el QR impreso: la mercancía no se
  /// queda en el almacén.
  Future<void> _openDetail(Map<String, dynamic> line,
      {bool isReturn = false}) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) =>
          SgaReceptionDistributionDetail(line: line, isReturn: isReturn),
    );
    if (mounted) _fetchPending();
  }

  /// Imprime la etiqueta QR de la línea para poder identificarla físicamente
  /// antes de distribuirla. Requerido antes de habilitar "Distribuir".
  ///
  /// Desde SPEC-070 el contenido y la maquetación los resuelve el backend a
  /// partir del id de la línea: aquí solo se elige el nº de copias.
  Future<void> _printQrForLine(Map<String, dynamic> line) async {
    final desc = line['short_desc']?.toString() ?? '';
    final copies = await SgaQrCopiesDialog.show(context, desc: desc);
    if (copies == null || copies <= 0) return;
    if (!mounted) return;

    await printSgaQrLabel(
      context: context,
      type: SgaQrLabelType.distributionLine,
      id: line['id'],
      copies: copies,
    );

    if (mounted) {
      setState(() => _printedLineIds.add(line['id']));
    }
  }

  // ─── Selección múltiple ─────────────────────────────────────────────────

  List<Map<String, dynamic>> get _selectableLines =>
      _lines.where(SgaReceptionBulkDistributionLogic.isSelectable).toList();

  List<Map<String, dynamic>> get _selectedLines =>
      _selectableLines.where((l) => _selectedIds.contains(l['id'])).toList();

  void _toggleSelect(Map<String, dynamic> line, bool value) {
    if (!SgaReceptionBulkDistributionLogic.isSelectable(line)) return;
    setState(() {
      if (value) {
        _selectedIds.add(line['id']);
      } else {
        _selectedIds.remove(line['id']);
      }
    });
  }

  void _toggleSelectAll(bool value) {
    setState(() {
      _selectedIds.clear();
      if (value) _selectedIds.addAll(_selectableLines.map((l) => l['id']));
    });
  }

  /// Etiquetas de todas las seleccionadas en una sola impresión.
  Future<void> _printSelected() async {
    final selected = _selectedLines;
    if (selected.isEmpty) return;
    final copies = await SgaQrCopiesDialog.show(context,
        desc: '${selected.length} líneas seleccionadas');
    if (copies == null || copies <= 0 || !mounted) return;
    final ok = await printSgaQrLabels(
      context: context,
      type: SgaQrLabelType.distributionLine,
      ids: selected.map((l) => l['id']).toList(),
      copies: copies,
    );
    if (ok && mounted) {
      setState(() => _printedLineIds.addAll(selected.map((l) => l['id'])));
    }
  }

  Future<void> _openBulk(bool crossdock) async {
    final selected = _selectedLines;
    if (selected.isEmpty) return;
    final saved = await SgaReceptionBulkDistributionSheet.show(context,
        lines: selected, crossdock: crossdock);
    if (saved && mounted) _fetchPending();
  }

  Widget _buildBulkBar(Color primary) {
    final selectable = _selectableLines;
    final selected = _selectedLines;
    final n = selected.length;
    final allSelected = selectable.isNotEmpty && n == selectable.length;
    // Misma regla que "Distribuir" en cada tarjeta: QR impreso.
    final allPrinted =
        n > 0 && selected.every((l) => _printedLineIds.contains(l['id']));
    final sameWarehouse =
        SgaReceptionBulkDistributionLogic.sameWarehouse(selected);
    final tooMany = n > SgaReceptionBulkDistributionLogic.maxLines;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: n > 0 ? primary.withOpacity(0.06) : Colors.transparent,
        border: Border.all(
            color: n > 0 ? primary.withOpacity(0.3) : Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Checkbox(
                value: allSelected ? true : (n > 0 ? null : false),
                tristate: true,
                onChanged: selectable.isEmpty
                    ? null
                    : (_) => _toggleSelectAll(!allSelected),
              ),
              Expanded(
                child: Text(n > 0 ? '$n seleccionadas' : 'Seleccionar todo',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              if (n > 0)
                TextButton(
                  onPressed: () => setState(_selectedIds.clear),
                  child: const Text('Quitar selección'),
                ),
            ],
          ),
          if (n > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: tooMany ? null : _printSelected,
                    icon: const Icon(Icons.qr_code_2, size: 16),
                    label: Text('Imprimir etiquetas ($n)'),
                  ),
                  const SizedBox(height: 6),
                  ElevatedButton.icon(
                    onPressed:
                        allPrinted && !tooMany ? () => _openBulk(false) : null,
                    icon: const Icon(Icons.place_outlined, size: 16),
                    label: Text('Guardar en slot ($n)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ElevatedButton.icon(
                    onPressed: sameWarehouse && !tooMany
                        ? () => _openBulk(true)
                        : null,
                    icon: const Icon(Icons.swap_horiz, size: 16),
                    label: Text('Trasladar a otro almacén ($n)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple.shade700,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                    ),
                  ),
                  if (tooMany)
                    _bulkHint('Máximo '
                        '${SgaReceptionBulkDistributionLogic.maxLines} líneas por lote')
                  else ...[
                    if (!allPrinted)
                      _bulkHint('Imprima el QR de todas las seleccionadas '
                          'antes de guardar en slot'),
                    if (!sameWarehouse)
                      _bulkHint('Para trasladar, todas tienen que ser del '
                          'mismo almacén de recepción'),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _bulkHint(String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      );

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ScaffoldGetAssetsComponent(
      codeTitle: 'Finalizar recepción',
      goBack: true,
      crossAxisAlignment: CrossAxisAlignment.start,
      widgetList: [
        if (_loadingOptions || _loadingLines) const LinearProgressIndicator(),
        const SizedBox(height: 8),
        SelectComponent(
          label: 'Almacén',
          items: _buildWarehouseItems(),
          value: _selectedWarehouse,
          onChanged: _warehouseOptions.isEmpty
              ? null
              : (v) {
                  setState(() => _selectedWarehouse = v);
                  _fetchPending();
                },
        ),
        if (!_loadingOptions && _warehouseOptions.isEmpty)
          const SgaNoWarehouseNotice(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _costCenterController,
                decoration: InputDecoration(
                  labelText: 'Centro de coste',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  isDense: true,
                ),
                onSubmitted: (_) => _fetchPending(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: 'Buscar',
                  hintText: 'SKU, descripción, nº albarán',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  isDense: true,
                ),
                onSubmitted: (_) => _fetchPending(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _fetchPending,
            icon: const Icon(Icons.search, size: 18),
            label: const Text('Filtrar'),
          ),
        ),
        const SizedBox(height: 8),
        if (!_loadingLines && _lines.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text('Sin líneas pendientes de distribuir',
                  style: TextStyle(color: Colors.grey)),
            ),
          )
        else ...[
          if (!_loadingLines) _buildBulkBar(primary),
          Column(
            children:
                _lines.map((line) => _buildLineCard(line, primary)).toList(),
          ),
        ],
      ],
    );
  }

  Widget _skuBadge(String sku) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
    );
  }

  Widget _buildLineCard(Map<String, dynamic> line, Color primary) {
    final sku = line['sku_code']?.toString() ?? '';
    final desc = line['short_desc']?.toString() ?? '';
    final costCenter = SgaReceptionDistributionLogic.costCenter(line);
    final pending = SgaReceptionDistributionLogic.pendingToDistribute(line);
    final distributed = line['distributed_quantity']?.toString() ?? '0';
    final returned =
        num.tryParse(line['returned_quantity']?.toString() ?? '') ?? 0;
    final crossdocked = SgaReceptionDistributionLogic.crossdockedQuantity(line);
    final total = line['quantity_validated']?.toString() ?? '0';
    final slotRaw = line['slot'];
    final slotCode = slotRaw is Map ? (slotRaw['code']?.toString() ?? '') : '';
    // Ubicaciones preferentes del artículo (principal con ★).
    final preferredLabel =
        SgaReceptionDistributionLogic.preferredSlotsLabel(line);
    final receptionRaw = line['reception'];
    final idAlbaran = receptionRaw is Map
        ? (receptionRaw['id_albaran']?.toString() ?? '')
        : '';
    final warehouseRaw = receptionRaw is Map ? receptionRaw['warehouse'] : null;
    final warehouseName =
        warehouseRaw is Map ? (warehouseRaw['name']?.toString() ?? '') : '';
    final done = pending <= 0;
    final printed = _printedLineIds.contains(line['id']);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (!done)
                SizedBox(
                  width: 32,
                  height: 24,
                  child: Checkbox(
                    value: _selectedIds.contains(line['id']),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (v) => _toggleSelect(line, v ?? false),
                  ),
                ),
              Expanded(
                child: sku.isEmpty
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: _skuBadge(sku),
                      ),
              ),
              if (!done)
                Tooltip(
                  message: 'Reportar: devolver a proveedor',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _openDetail(line, isReturn: true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.report_outlined,
                              size: 14, color: Colors.red.shade700),
                          const SizedBox(width: 4),
                          Text('Reportar',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.red.shade700)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (warehouseName.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12, top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.warehouse_outlined,
                      size: 12, color: Colors.blue.shade700),
                  const SizedBox(width: 4),
                  Text(warehouseName,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue.shade700)),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _mainPhotoThumb(line),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                          _InfoChip(label: 'Enviada', value: '$crossdocked'),
                        _InfoChip(label: 'Pendiente', value: '$pending'),
                        if (costCenter.isNotEmpty)
                          _InfoChip(label: 'C. Coste', value: costCenter),
                        if (slotCode.isNotEmpty)
                          _InfoChip(label: 'Slot común', value: slotCode),
                        if (preferredLabel.isNotEmpty)
                          _InfoChip(label: 'Preferente', value: preferredLabel),
                        if (idAlbaran.isNotEmpty)
                          _InfoChip(label: 'Albarán', value: idAlbaran),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _openPhotos(line),
              icon: const Icon(Icons.add_a_photo_outlined, size: 16),
              label: const Text('Fotos, proveedores y códigos'),
              style: OutlinedButton.styleFrom(
                foregroundColor: primary,
                side: BorderSide(color: primary.withOpacity(0.4)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (done)
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Completado'),
                style: ElevatedButton.styleFrom(
                  disabledBackgroundColor: Colors.grey.shade400,
                  disabledForegroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _printQrForLine(line),
                    icon: Icon(
                        printed ? Icons.check_circle_outline : Icons.qr_code_2,
                        size: 16),
                    label: Text(printed ? 'QR impreso' : 'Imprimir QR'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          printed ? Colors.green.shade600 : primary,
                      side: BorderSide(
                          color: printed
                              ? Colors.green.shade300
                              : primary.withOpacity(0.4)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: printed ? () => _openDetail(line) : null,
                    icon: const Icon(Icons.call_split, size: 16),
                    label: const Text('Distribuir'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          if (!done && !printed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Imprima el QR antes de distribuir',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
            ),
        ],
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
