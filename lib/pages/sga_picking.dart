import 'dart:async';
import 'dart:ui' as ui;
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/sga_direct_consumption_form.dart';
import 'package:flutter_application_1/pages/sga_direct_consumption_logic.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';
import 'package:flutter_application_1/services/sga_min_stock_inventory.dart';
import 'package:flutter_application_1/services/sga_location_inventory.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter_application_1/pages/sga_picking_logic.dart';

class SgaPicking extends StatefulWidget {
  const SgaPicking({super.key});

  @override
  State<SgaPicking> createState() => _SgaPickingState();
}

class _SgaPickingState extends State<SgaPicking> {
  int _currentStep = 0;

  /// 'consumption' | 'transfer' (órdenes de picking) | 'direct' (consumo
  /// inmediato por OT o CECO, sin orden previa).
  String _filterType = 'consumption';

  /// Permiso de consumo inmediato. Hasta que responde el servidor (o si
  /// falla) la opción «Consumo» no se muestra.
  SgaConsumptionPermissions _consumption = SgaConsumptionPermissions.none;

  List<dynamic> _warehouses = [];
  bool _loadingWarehouses = false;
  dynamic _selectedWarehouse;

  List<dynamic> _orders = [];
  bool _loadingOrders = false;

  Map<String, dynamic>? _orderDetail;
  bool _loadingDetail = false;
  bool _loadingComplete = false;
  bool _loadingReport = false;

  final Map<int, TextEditingController> _lineControllers = {};
  final Map<int, bool> _lineConfirmed = {};
  final Map<int, Map<String, dynamic>> _lineDestSlots = {};

  String? _qrData;
  bool _qrConfirmed = false;
  bool _downloadingPackingList = false;
  Set<dynamic> _dueArticleIds = {};
  bool _loadingDueArticles = false;

  List<dynamic> get _filteredOrders =>
      _orders.where((o) => o['type'] == _filterType).toList();

  bool get _allLinesConfirmed {
    if (_orderDetail == null) return false;
    final lines = (_orderDetail!['lines'] as List?) ?? [];
    final active = lines.where((l) => l['status'] != 'cancelled').toList();
    if (active.isEmpty) return false;
    return active.every((l) => _lineConfirmed[l['id'] as int] == true);
  }

  bool get _canComplete {
    if (!_allLinesConfirmed) return false;
    if (_filterType == 'transfer') return _qrConfirmed;
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouses();
      _fetchConsumptionPermissions();
    });
  }

  @override
  void dispose() {
    for (final c in _lineControllers.values) c.dispose();
    super.dispose();
  }

  void _reset() {
    for (final c in _lineControllers.values) c.dispose();
    _lineControllers.clear();
    _lineConfirmed.clear();
    _lineDestSlots.clear();
    setState(() {
      _currentStep = 0;
      _orderDetail = null;
      _orders = [];
      _qrData = null;
      _qrConfirmed = false;
    });
  }

  // ── API ──────────────────────────────────────────────────────────────────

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

  Future<void> _fetchWarehouses() async {
    setState(() => _loadingWarehouses = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
        loader: false,
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      if (mounted) {
        setState(() => _warehouses = data);
        final id = sgaDefaultWarehouseId(_warehouses, _selectedWarehouse);
        if (id != _selectedWarehouse) _onWarehouseSelected(id);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingWarehouses = false);
    }
  }

  void _onWarehouseSelected(dynamic v) {
    setState(() {
      _selectedWarehouse = v;
      _orders = [];
    });
    if (v != null) {
      _fetchOrders();
      _fetchDueArticles();
    }
  }

  Future<void> _fetchOrders() async {
    if (_selectedWarehouse == null) return;
    setState(() => _loadingOrders = true);
    try {
      final wId = _selectedWarehouse;
      final results = await Future.wait<dynamic>([
        GetHttpClientCustom().getDio(
          context: context,
          urlPath:
              'api/v1/sga/internal/orders/list?status=pending&warehouse_id=$wId',
          loader: false,
        ),
        GetHttpClientCustom().getDio(
          context: context,
          urlPath:
              'api/v1/sga/internal/orders/list?status=in_picking&warehouse_id=$wId',
          loader: false,
        ),
      ]);
      final List pending = (results[0] is Map && results[0]['data'] is List)
          ? results[0]['data']
          : [];
      final List inPicking = (results[1] is Map && results[1]['data'] is List)
          ? results[1]['data']
          : [];
      if (mounted) setState(() => _orders = [...pending, ...inPicking]);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOrders = false);
    }
  }

  Future<void> _openOrder(Map<String, dynamic> order) async {
    setState(() => _loadingDetail = true);
    try {
      final orderId = order['id'];

      if (order['status'] == 'pending') {
        await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/sga/internal/orders/$orderId/start-picking',
          jsonData: FormData.fromMap({}),
          loader: false,
        );
      }

      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/internal/orders/$orderId',
        loader: false,
      );
      final detail = (res is Map && res['data'] is Map)
          ? Map<String, dynamic>.from(res['data'])
          : null;
      if (detail == null || !mounted) return;

      for (final c in _lineControllers.values) c.dispose();
      _lineControllers.clear();
      _lineConfirmed.clear();
      _lineDestSlots.clear();

      final lines = (detail['lines'] as List?) ?? [];
      for (final line in lines) {
        if (line['status'] == 'cancelled') continue;
        final lineId = line['id'] as int;
        final requested = (line['requested_quantity'] as num?)?.toDouble() ?? 0;
        final available = (line['available_stock'] as num?)?.toDouble() ?? 0;
        final initial = requested <= available ? requested : available;
        _lineControllers[lineId] =
            TextEditingController(text: initial.toInt().toString());
        _lineConfirmed[lineId] = line['status'] == 'picked';
      }

      setState(() {
        _orderDetail = detail;
        _qrData = null;
        _qrConfirmed = false;
        _currentStep = 1;
        // Al retomar un traslado con todas las líneas ya recogidas (p. ej. tras
        // cerrar la app) no queda ninguna línea por confirmar que genere el QR:
        // se genera aquí para poder validarlo y completar la orden.
        // El consumo muestra el QR de la orden y la descarga del comprobante
        // desde que se abre, sin esperar a recoger las líneas (TOBALINA-1043).
        if (_filterType == 'consumption' || _allLinesConfirmed) {
          _qrData = detail['code']?.toString() ?? detail['id']?.toString();
        }
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  Future<void> _confirmLine(int orderId, int lineId, double qty) async {
    try {
      final body = <String, dynamic>{'picked_quantity': qty};
      if (_filterType == 'transfer' && _lineDestSlots[lineId] != null) {
        body['destination_slot_id'] = _lineDestSlots[lineId]!['id'];
      }
      await GetHttpClientCustom().putJsonDio(
        context: context,
        urlPath: 'api/v1/sga/internal/orders/$orderId/lines/$lineId',
        jsonData: body,
        loader: false,
      );
      if (mounted) {
        setState(() {
          _lineConfirmed[lineId] = true;
          if (_allLinesConfirmed && _qrData == null) {
            // El backend agrupa los traslados del picking con
            // group_uuid = code de la orden: el QR debe codificar ese valor.
            _qrData = _orderDetail?['code']?.toString() ??
                _orderDetail?['id']?.toString();
            _qrConfirmed = false;
          }
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Artículo recogido'));
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  List<SgaMinStockEntry> _minStockEntriesFromLines() {
    final lines = (_orderDetail?['lines'] as List?) ?? [];
    return [
      for (final line in lines)
        if (line['status'] != 'cancelled' &&
            (line['line_type']?.toString() ?? 'article') != 'kit')
          _minStockEntry(line),
    ];
  }

  SgaMinStockEntry _minStockEntry(Map line) {
    final lineId = line['id'] as int;
    final article = line['article'] as Map?;
    final slot = line['slot'] as Map?;
    final articleId = line['article_id'] ?? article?['id'] ?? lineId.toString();
    return SgaMinStockEntry(
      articleId: articleId,
      name: article?['short_desc']?.toString() ?? articleId.toString(),
      code: article?['sku_code']?.toString() ?? '',
      minStock: slot?['article']?['min_stock'] ?? article?['min_stock'],
      slotId: slot?['id'],
      slotCode: slot?['code']?.toString() ?? '',
      stockQty: (line['available_stock'] as num?)?.toDouble() ?? 0.0,
      selectedQty:
          double.tryParse(_lineControllers[lineId]?.text ?? '0') ?? 0.0,
    );
  }

  Future<void> _refreshOrderDetail() async {
    if (_orderDetail == null) return;
    try {
      final orderId = _orderDetail!['id'];
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/internal/orders/$orderId',
        loader: false,
      );
      final detail = (res is Map && res['data'] is Map)
          ? Map<String, dynamic>.from(res['data'])
          : null;
      if (detail != null && mounted) setState(() => _orderDetail = detail);
    } catch (_) {}
  }

  Future<void> _completeOrder() async {
    if (_orderDetail == null) return;

    final saved = await SgaMinStockInventory.promptIfNeeded(
      context,
      entries: _minStockEntriesFromLines(),
      dueArticleIds: _dueArticleIds,
      warehouseId: _selectedWarehouse,
    );
    if (!mounted) return;
    if (saved != null) {
      if (saved == true) await _refreshOrderDetail();
      if (!mounted) return;
      await _fetchDueArticles();
      if (!mounted) return;
    }

    setState(() => _loadingComplete = true);
    try {
      final orderId = _orderDetail!['id'];
      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/internal/orders/$orderId/complete',
        jsonData: FormData.fromMap({}),
        loader: false,
      );
      if (!mounted) return;
      final data = res.data;
      final dataJson = jsonDecode(data);
      final isPartial = dataJson['partial'] == true;
      final failedLines = dataJson['failed_lines'] as List? ?? [];
      final completedIds = res is Map
          ? (dataJson['completed_line_ids'] as List? ?? [])
          : <dynamic>[];

      if (isPartial && failedLines.isNotEmpty) {
        // Revertir en UI: las líneas rechazadas vuelven a "no confirmado"
        for (final fl in failedLines) {
          final lid = fl['line_id'] as int?;
          if (lid != null) _lineConfirmed[lid] = false;
        }
        // Marcar en UI las líneas aceptadas por SAP como confirmadas
        for (final id in completedIds) {
          _lineConfirmed[id as int] = true;
        }
        setState(() {});

        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(
              'SAP rechazó ${failedLines.length} línea(s). Revisa y vuelve a intentarlo.'),
        );

        // Consumo interno (va a SAP; el traslado no): se ofrece inventariar las
        // ubicaciones rechazadas (genera una solicitud de ajuste de stock con lo
        // que se declare). El consumo inmediato lo ofrece en su propio diálogo.
        final offerInventory = _filterType == 'consumption' &&
            SgaLocationInventory.canOffer(_selectedWarehouse, failedLines);
        final wantsInventory = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (ctx) => _SapFailedLinesSheet(
            failedLines: failedLines,
            canCreateInventory: offerInventory,
          ),
        );
        if (wantsInventory == true && mounted) {
          await SgaLocationInventory.openForFailedLines(
            context,
            warehouseId: _selectedWarehouse,
            failedLines: failedLines,
          );
        }
        if (mounted) await _refreshOrderDetail();
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Orden completada'));
        // Consumo: ofrecer el comprobante con QR antes de salir.
        if (_filterType == 'consumption') {
          await _offerPackingListAfterComplete();
        }
        if (mounted) Navigator.of(context).pop();
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    } finally {
      if (mounted) setState(() => _loadingComplete = false);
    }
  }

  Future<void> _reportIncident() async {
    if (_orderDetail == null) return;

    final comment = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => const _ReportIncidentSheet(),
    );
    if (comment == null || comment.trim().isEmpty || !mounted) return;

    setState(() => _loadingReport = true);
    try {
      final orderId = _orderDetail!['id'];
      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/internal/orders/$orderId/report-incident',
        jsonData: {'comment': comment.trim()},
        loader: false,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
          'Incidencia reportada. Administradores notificados.'));
      Navigator.of(context).pop();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    } finally {
      if (mounted) setState(() => _loadingReport = false);
    }
  }

  Future<void> _pickDestinationSlot(int lineId) async {
    final slot = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) =>
          _PickingSlotPickerSheet(warehouseId: _selectedWarehouse),
    );
    if (slot == null || !mounted) return;
    setState(() => _lineDestSlots[lineId] = Map<String, dynamic>.from(slot));
  }

  /// Descarga el PDF de la orden generado en el backend (packing list del
  /// traslado o comprobante del consumo, ambos con el QR) y abre el diálogo
  /// de imprimir / guardar / compartir.
  Future<void> _downloadPackingList() async {
    if (_orderDetail == null || _downloadingPackingList) return;
    final orderId = _orderDetail!['id'];
    final code = _orderDetail!['code']?.toString() ?? '$orderId';
    final prefix = _filterType == 'consumption' ? 'consumo' : 'packing-list';
    setState(() => _downloadingPackingList = true);
    try {
      final bytes = await GetHttpClientCustom().getBytesDio(
        context: context,
        urlPath: 'api/v1/sga/internal/orders/$orderId/packing-list',
        queryParameters: {'format': 'pdf'},
        loader: false,
      );
      if (!mounted) return;
      await Printing.layoutPdf(
        name: '$prefix-$code.pdf',
        onLayout: (_) async => bytes,
      );
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    } finally {
      if (mounted) setState(() => _downloadingPackingList = false);
    }
  }

  Future<void> _offerPackingListAfterComplete() async {
    final download = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Consumo completado'),
        content: const Text(
            '¿Quieres descargar el comprobante del consumo (PDF con QR)?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Ahora no')),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.picture_as_pdf, size: 18),
            label: const Text('Descargar'),
          ),
        ],
      ),
    );
    if (download == true && mounted) await _downloadPackingList();
  }

  Future<void> _printQr() async {
    if (_qrData == null || _orderDetail == null) return;
    final code = _orderDetail!['code']?.toString() ?? '';
    final warehouseFrom = _orderDetail!['warehouse_from'] as Map?;
    final warehouseTo = _orderDetail!['warehouse_to'] as Map?;
    final lines = (_orderDetail!['lines'] as List?) ?? [];
    final active = lines.where((l) => l['status'] != 'cancelled').toList();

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

    final labelStyle = pw.TextStyle(
        fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700);
    final valueStyle =
        pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);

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
                    pw.Text('TRASLADO',
                        style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                            letterSpacing: 1.5)),
                    pw.Text('PICKING SGA',
                        style: pw.TextStyle(
                            fontSize: 7,
                            color: PdfColors.grey300,
                            letterSpacing: 0.8)),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border:
                          pw.Border.all(color: PdfColors.grey300, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Image(img, width: 120, height: 120),
                        pw.SizedBox(height: 4),
                        pw.Text('Escanear para validar',
                            style: pw.TextStyle(
                                fontSize: 6.5, color: PdfColors.grey600)),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 14),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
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
                              pw.Text('ORDEN', style: labelStyle),
                              pw.SizedBox(height: 2),
                              pw.Text(code, style: valueStyle),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 8),
                        pw.Text('FECHA', style: labelStyle),
                        pw.SizedBox(height: 2),
                        pw.Text(dateStr, style: valueStyle),
                        pw.SizedBox(height: 8),
                        if (warehouseFrom != null) ...[
                          pw.Text('ORIGEN', style: labelStyle),
                          pw.SizedBox(height: 2),
                          pw.Text(warehouseFrom['name']?.toString() ?? '',
                              style: valueStyle),
                          pw.SizedBox(height: 8),
                        ],
                        if (warehouseTo != null) ...[
                          pw.Text('DESTINO', style: labelStyle),
                          pw.SizedBox(height: 2),
                          pw.Text(warehouseTo['name']?.toString() ?? '',
                              style: valueStyle),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (active.isNotEmpty) ...[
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
                      pw.Text('ARTÍCULOS',
                          style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey700)),
                      pw.SizedBox(height: 4),
                      pw.Divider(color: PdfColors.grey300, thickness: 0.5),
                      ...active.map((l) {
                        final art = l['article'] as Map?;
                        final desc = art?['short_desc']?.toString() ?? '';
                        final sku = art?['sku_code']?.toString() ?? '';
                        final qty = l['requested_quantity']?.toString() ?? '';
                        return pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                          child: pw.Row(
                            children: [
                              pw.Expanded(
                                flex: 3,
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw.CrossAxisAlignment.start,
                                  children: [
                                    if (sku.isNotEmpty)
                                      pw.Text(sku,
                                          style: pw.TextStyle(
                                              fontSize: 6.5,
                                              color: PdfColors.grey600,
                                              fontWeight: pw.FontWeight.bold)),
                                    pw.Text(desc,
                                        style: pw.TextStyle(fontSize: 8)),
                                  ],
                                ),
                              ),
                              pw.Text(qty,
                                  style: pw.TextStyle(
                                      fontSize: 8,
                                      fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300, thickness: 0.5),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Generado el $dateStr',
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isDirect = _filterType == 'direct' && _consumption.isUsable;

    return ScaffoldGetAssetsComponent(
      goBack: true,
      codeTitle: isDirect ? 'Consumo SGA' : 'Picking SGA',
      widgetList: [
        if (!isDirect &&
            (_loadingWarehouses ||
                _loadingOrders ||
                _loadingDetail ||
                _loadingComplete ||
                _loadingReport ||
                _loadingDueArticles))
          const LinearProgressIndicator(),

        // ── Type filter ──────────────────────────────────────
        _buildTypeSwitcher(primary),

        if (isDirect)
          SgaDirectConsumptionForm(
            allowedWarehouseIds: _consumption.warehouseIds,
          )
        else
          // ── Stepper ───────────────────────────────────────────
          Stepper(
            currentStep: _currentStep,
            physics: const NeverScrollableScrollPhysics(),
            controlsBuilder: (ctx, details) {
              if (_currentStep == 0) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    onPressed: (_loadingOrders || _selectedWarehouse == null)
                        ? null
                        : _fetchOrders,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Actualizar'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ElevatedButton(
                      onPressed: (_canComplete &&
                              !_loadingComplete &&
                              !_loadingDueArticles)
                          ? _completeOrder
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _loadingComplete
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Completar orden'),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: (_loadingComplete ||
                              _loadingReport ||
                              _loadingDetail ||
                              _loadingDueArticles)
                          ? null
                          : _reportIncident,
                      icon: const Icon(Icons.report_problem_outlined, size: 16),
                      label: const Text('Reportar incidencia'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.deepOrange.shade700,
                        side: BorderSide(color: Colors.deepOrange.shade300),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton(
                      onPressed: _loadingComplete ||
                              _loadingReport ||
                              _loadingDetail ||
                              _loadingDueArticles
                          ? null
                          : _reset,
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Volver'),
                    ),
                  ],
                ),
              );
            },
            onStepContinue: null,
            onStepCancel: null,
            steps: [
              _buildStep0(primary),
              _buildStep1(primary),
            ],
          ),
      ],
    );
  }

  /// Con el permiso de consumo inmediato hay tres opciones y se desplazan en
  /// horizontal; sin él quedan las dos de siempre repartiendo el ancho. Solo
  /// se cambia de tipo con la lista de órdenes a la vista (paso 0).
  Widget _buildTypeSwitcher(Color primary) {
    final types = [
      (
        'consumption',
        'Orden de picking',
        'Retirar del almacén',
        Icons.inventory_2_outlined
      ),
      if (_consumption.isUsable)
        (
          'direct',
          'Consumo directo',
          'Por OT o CECO',
          Icons.shopping_cart_checkout
        ),
      ('transfer', 'Traslado', 'Entre almacenes', Icons.swap_horiz),
    ];
    final scrollable = types.length > 2;

    Widget card((String, String, String, IconData) t) => _TypeCard(
          title: t.$2,
          subtitle: t.$3,
          icon: t.$4,
          selected: _filterType == t.$1,
          primary: primary,
          onTap: () {
            if (_filterType != t.$1 && _currentStep == 0) {
              setState(() => _filterType = t.$1);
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

  // ── Step 0: Order list ────────────────────────────────────────────────────

  Step _buildStep0(Color primary) {
    final filtered = _filteredOrders;
    return Step(
      title: Text(_filterType == 'consumption'
          ? 'Órdenes de consumo'
          : 'Órdenes de traslado'),
      isActive: _currentStep >= 0,
      state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_loadingWarehouses)
            const LinearProgressIndicator()
          else
            SelectComponent(
              label: 'Almacén de origen',
              items: _warehouses.map((w) {
                final val = w['id'] ?? w['value'] ?? w;
                final label = (w['name'] ?? w['label'] ?? w).toString();
                return DropdownMenuItem(value: val, child: Text(label));
              }).toList(),
              value: _selectedWarehouse,
              onChanged: _warehouses.isEmpty ? null : _onWarehouseSelected,
              validator: (v) => v == null ? 'Requerido' : null,
            ),
          if (!_loadingWarehouses && _warehouses.isEmpty)
            const SgaNoWarehouseNotice(),
          const SizedBox(height: 16),
          if (_warehouses.isEmpty)
            const SizedBox.shrink()
          else if (_selectedWarehouse == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text('Selecciona un almacén para ver las órdenes',
                    style: TextStyle(color: Colors.grey)),
              ),
            )
          else if (_loadingOrders)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No hay órdenes disponibles',
                    style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            ...filtered.map(
                (o) => _buildOrderCard(Map<String, dynamic>.from(o), primary)),
        ],
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order, Color primary) {
    final code = order['code']?.toString() ?? '';
    final status = order['status']?.toString() ?? '';
    final warehouseFrom = order['warehouse_from'] as Map?;
    final warehouseTo = order['warehouse_to'] as Map?;
    final requestedBy = order['requested_by'] as Map?;
    final observations = order['observations']?.toString() ?? '';
    final isInPicking = status == 'in_picking';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: isInPicking ? primary.withOpacity(0.4) : Colors.grey.shade200,
          width: isInPicking ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: isInPicking
                  ? primary.withOpacity(0.07)
                  : Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (code.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(code,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                        letterSpacing: 0.5,
                      )),
                ),
              const Spacer(),
              _StatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              if (warehouseFrom != null)
                _InfoChip(
                    label: 'Origen',
                    value: warehouseFrom['name']?.toString() ?? ''),
              if (warehouseTo != null)
                _InfoChip(
                    label: 'Destino',
                    value: warehouseTo['name']?.toString() ?? ''),
              if (requestedBy != null)
                _InfoChip(
                    label: 'Solicitado por',
                    value:
                        '${requestedBy['name'] ?? ''} ${requestedBy['first_last_name'] ?? ''}'
                            .trim()),
            ],
          ),
          if (observations.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(observations,
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _loadingDetail ? null : () => _openOrder(order),
              icon: Icon(
                  isInPicking
                      ? Icons.play_arrow_outlined
                      : Icons.start_outlined,
                  size: 16),
              label:
                  Text(isInPicking ? 'Continuar picking' : 'Iniciar picking'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Step 1: Picking lines ─────────────────────────────────────────────────

  Step _buildStep1(Color primary) {
    if (_orderDetail == null) {
      return const Step(
        title: Text('Picking'),
        isActive: false,
        content: SizedBox.shrink(),
      );
    }

    final code = _orderDetail!['code']?.toString() ?? '';
    final warehouseFrom = _orderDetail!['warehouse_from'] as Map?;
    final warehouseTo = _orderDetail!['warehouse_to'] as Map?;
    final observations = _orderDetail!['observations']?.toString() ?? '';
    final lines = (_orderDetail!['lines'] as List?) ?? [];
    final active = lines.where((l) => l['status'] != 'cancelled').toList();
    final confirmedCount =
        active.where((l) => _lineConfirmed[l['id'] as int] == true).length;

    return Step(
      title: Text('Picking — $code'),
      isActive: _currentStep >= 1,
      state: StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.04),
              border: Border.all(color: primary.withOpacity(0.15)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    if (warehouseFrom != null)
                      _InfoChip(
                          label: 'Origen',
                          value: warehouseFrom['name']?.toString() ?? ''),
                    if (warehouseTo != null)
                      _InfoChip(
                          label: 'Destino',
                          value: warehouseTo['name']?.toString() ?? ''),
                  ],
                ),
                if (observations.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(observations,
                      style: TextStyle(
                          fontSize: 11.5, color: Colors.grey.shade600)),
                ],
              ],
            ),
          ),
          _buildWorkOrderInfo(primary),
          const SizedBox(height: 12),

          // QR del consumo arriba, visible al abrir la orden (TOBALINA-1043).
          if (_filterType == 'consumption' && _qrData != null) ...[
            _buildQrSection(),
            const SizedBox(height: 12),
          ],

          // Progress badge
          Container(
            margin: const EdgeInsets.only(bottom: 12),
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
                    '$confirmedCount/${active.length}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$confirmedCount de ${active.length} línea(s) recogida(s)',
                  style: TextStyle(
                      color: primary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),

          ...active.map((line) => _buildLineCard(line, primary)),

          // ── QR del traslado (abajo: se genera al recoger todo) ──
          if (_filterType == 'transfer' && _qrData != null) ...[
            const SizedBox(height: 8),
            _buildQrSection(),
          ],
        ],
      ),
    );
  }

  /// QR de la orden con imprimir QR y descargar el PDF del backend (packing
  /// list / comprobante). En el traslado añade la confirmación de entrega.
  Widget _buildQrSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
              _filterType == 'transfer'
                  ? 'Código QR del traslado'
                  : 'Código QR del consumo',
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _downloadingPackingList ? null : _downloadPackingList,
              icon: _downloadingPackingList
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.picture_as_pdf, size: 18),
              label: Text(_filterType == 'transfer'
                  ? 'Descargar packing list (PDF)'
                  : 'Descargar (PDF)'),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
          if (_filterType == 'transfer') ...[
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
        ],
      ),
    );
  }

  /// Datos de la orden de trabajo SAP y del centro de coste. Meramente
  /// informativo: no cambia nada del picking. Si la orden no tiene ninguno, no
  /// se pinta nada.
  Widget _buildWorkOrderInfo(Color primary) {
    final rows = SgaPickingLogic.workOrderRows(_orderDetail!);
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_outlined, size: 16, color: primary),
              const SizedBox(width: 6),
              Text('Orden de trabajo / Centro de coste',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primary)),
            ],
          ),
          const SizedBox(height: 6),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: _InfoChip(label: row.$1, value: row.$2),
            ),
        ],
      ),
    );
  }

  Widget _buildLineCard(dynamic line, Color primary) {
    final lineId = line['id'] as int;
    final lineType = line['line_type']?.toString() ?? 'article';
    final isKit = lineType == 'kit';
    final article = line['article'] as Map?;
    final kit = line['kit'] as Map?;
    final slot = line['slot'] as Map?;
    final shortDesc = isKit
        ? (kit?['name']?.toString() ?? '')
        : (article?['short_desc']?.toString() ?? '');
    final skuCode = isKit
        ? (kit?['sku_code']?.toString() ?? '')
        : (article?['sku_code']?.toString() ?? '');
    final kitItems = isKit ? ((kit?['items'] as List?) ?? []) : <dynamic>[];
    final slotCode = slot?['code']?.toString() ?? '';
    final available = (line['available_stock'] as num?)?.toDouble() ?? 0;
    final requested = (line['requested_quantity'] as num?)?.toDouble() ?? 0;
    final confirmed = _lineConfirmed[lineId] == true;
    final ctrl = _lineControllers[lineId];
    final orderId = _orderDetail!['id'] as int;
    final maxQty = requested <= available ? requested : available;

    final destSlot = _lineDestSlots[lineId];
    final destSlotCode = destSlot?['code']?.toString() ?? '';
    final hasDestSlot = destSlot != null;
    final ctrlQty = int.tryParse(ctrl?.text ?? '0') ?? 0;
    final canConfirm = ctrlQty > 0 &&
        ctrlQty <= maxQty.toInt() &&
        (_filterType == 'consumption' ||
            (_filterType == 'transfer' && hasDestSlot));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: confirmed ? Colors.green.shade300 : Colors.grey.shade200,
          width: confirmed ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: confirmed
                  ? Colors.green.withOpacity(0.06)
                  : Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isKit)
            Container(
              margin: const EdgeInsets.only(bottom: 4, right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade50,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.deepPurple.shade100),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.layers,
                      size: 11, color: Colors.deepPurple.shade400),
                  const SizedBox(width: 3),
                  Text('KIT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.deepPurple.shade600,
                        letterSpacing: 0.5,
                      )),
                ],
              ),
            ),
          if (skuCode.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(skuCode,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                    letterSpacing: 0.5,
                  )),
            ),
          if (confirmed)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle,
                      size: 12, color: Colors.green.shade600),
                  const SizedBox(width: 4),
                  Text('Recogido',
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          if (shortDesc.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(shortDesc,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ],

          // ── Kit composition ───────────────────────────────
          if (isKit && kitItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.deepPurple.shade100),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Contiene:',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.deepPurple.shade400)),
                  const SizedBox(height: 4),
                  ...kitItems.map<Widget>((item) {
                    final itemArticle = item['article'] as Map?;
                    final itemDesc = itemArticle?['short_desc']?.toString() ??
                        '#${item['article_id']}';
                    final itemQty = (item['quantity'] as num?)?.toDouble() ?? 0;
                    final qtyLabel =
                        itemQty % 1 == 0 ? '${itemQty.toInt()}×' : '$itemQty×';
                    return Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Row(
                        children: [
                          Icon(Icons.circle,
                              size: 5, color: Colors.deepPurple.shade300),
                          const SizedBox(width: 6),
                          Text(qtyLabel,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.deepPurple.shade600)),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(itemDesc,
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              if (slotCode.isNotEmpty)
                _InfoChip(label: 'Origen', value: slotCode),
              _InfoChip(
                  label: 'Disponible', value: available.toInt().toString()),
              _InfoChip(
                  label: 'Solicitado', value: requested.toInt().toString()),
            ],
          ),

          // ── Destination slot (transfer only) ─────────────
          if (_filterType == 'transfer' && !confirmed) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: hasDestSlot
                    ? primary.withOpacity(0.04)
                    : Colors.orange.shade50,
                border: Border.all(
                    color: hasDestSlot
                        ? primary.withOpacity(0.18)
                        : Colors.orange.shade200),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    hasDestSlot
                        ? Icons.location_on
                        : Icons.location_off_outlined,
                    size: 16,
                    color: hasDestSlot ? primary : Colors.orange.shade600,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasDestSlot
                          ? 'Destino: $destSlotCode'
                          : 'Sin ubicación destino',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: hasDestSlot ? primary : Colors.orange.shade700,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _pickDestinationSlot(lineId),
                    child: Text(
                      hasDestSlot ? 'Cambiar' : 'Seleccionar',
                      style: TextStyle(
                          fontSize: 12,
                          color: primary,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (!confirmed && ctrl != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(isKit ? 'Unidades de kit' : 'Cantidad',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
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
                        primary: primary,
                        enabled: (int.tryParse(ctrl.text) ?? 0) > 0,
                        onTap: () {
                          final n = int.tryParse(ctrl.text) ?? 0;
                          if (n > 0) {
                            setState(() => ctrl.text = (n - 1).toString());
                          }
                        },
                      ),
                      SizedBox(
                        width: 52,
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
                            final n = int.tryParse(v) ?? 0;
                            if (n > maxQty.toInt()) {
                              setState(
                                  () => ctrl.text = maxQty.toInt().toString());
                            } else {
                              setState(() {});
                            }
                          },
                        ),
                      ),
                      _QtyBtn(
                        label: '+',
                        primary: primary,
                        enabled:
                            (int.tryParse(ctrl.text) ?? 0) < maxQty.toInt(),
                        onTap: () {
                          final n = int.tryParse(ctrl.text) ?? 0;
                          if (n < maxQty.toInt()) {
                            setState(() => ctrl.text = (n + 1).toString());
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: canConfirm
                    ? () {
                        final qty = double.tryParse(ctrl.text) ?? 0;
                        _confirmLine(orderId, lineId, qty);
                      }
                    : null,
                icon: const Icon(Icons.check, size: 16),
                label: Text(isKit ? 'Recoger kit' : 'Recoger'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── SAP failed lines sheet ──────────────────────────────────────────────────

class _SapFailedLinesSheet extends StatelessWidget {
  final List<dynamic> failedLines;

  /// Muestra "Crear inventario de la ubicación"; al pulsarlo cierra con `true`.
  final bool canCreateInventory;
  const _SapFailedLinesSheet(
      {required this.failedLines, this.canCreateInventory = false});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              Icon(Icons.warning_amber_rounded,
                  color: Colors.orange.shade700, size: 20),
              const SizedBox(width: 8),
              Text(
                'Líneas rechazadas por SAP',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.orange.shade800),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Las siguientes líneas fueron revertidas. Vuelve a recogerlas e intenta completar de nuevo.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.45),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: failedLines.length,
              itemBuilder: (_, i) {
                final fl = failedLines[i] as Map;
                final reason = fl['reason']?.toString() ?? 'Error SAP';
                final matnr = fl['matnr']?.toString() ?? '';
                final lineId = fl['line_id']?.toString() ?? '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    border: Border.all(color: Colors.orange.shade200),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline,
                          size: 16, color: Colors.orange.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (matnr.isNotEmpty)
                              Text(matnr,
                                  style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey)),
                            Text(reason,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500)),
                            if (lineId.isNotEmpty)
                              Text('Línea #$lineId',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (canCreateInventory) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: const Text('Crear inventario de la ubicación'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.orange.shade800,
                  side: BorderSide(color: Colors.orange.shade300),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Entendido'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Report incident sheet ──────────────────────────────────────────────────

class _ReportIncidentSheet extends StatefulWidget {
  const _ReportIncidentSheet();

  @override
  State<_ReportIncidentSheet> createState() => _ReportIncidentSheetState();
}

class _ReportIncidentSheetState extends State<_ReportIncidentSheet> {
  final TextEditingController _commentCtrl = TextEditingController();
  bool _touched = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final comment = _commentCtrl.text.trim();
    final valid = comment.isNotEmpty;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Icon(Icons.report_problem_outlined,
                    color: Colors.deepOrange.shade700, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Reportar incidencia',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.deepOrange.shade800),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Describe el problema (p. ej. no hay stock suficiente para completar la orden). Se notificará a los administradores.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentCtrl,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() => _touched = true),
              decoration: InputDecoration(
                hintText: 'Escribe el detalle de la incidencia...',
                errorText: (_touched && !valid)
                    ? 'El comentario es obligatorio'
                    : null,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(12),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed:
                        valid ? () => Navigator.of(context).pop(comment) : null,
                    icon: const Icon(Icons.send, size: 16),
                    label: const Text('Reportar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange.shade700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// ─── Slot picker sheet ────────────────────────────────────────────────────────

class _PickingSlotPickerSheet extends StatefulWidget {
  final dynamic warehouseId;
  const _PickingSlotPickerSheet({required this.warehouseId});

  @override
  State<_PickingSlotPickerSheet> createState() =>
      _PickingSlotPickerSheetState();
}

class _PickingSlotPickerSheetState extends State<_PickingSlotPickerSheet> {
  List<dynamic> _slots = [];
  List<dynamic> _filtered = [];
  bool _loading = false;
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/location/slots/dependency/crossdocking?warehouse_id=${widget.warehouseId}',
        loader: false,
      );
      final List data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      if (mounted) {
        setState(() {
          _slots = data;
          _filtered = data;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final lower = q.toLowerCase();
      setState(() {
        _filtered = q.isEmpty
            ? _slots
            : _slots.where((s) {
                final code = (s as Map)['code']?.toString().toLowerCase() ?? '';
                final den = s['denominacion']?.toString().toLowerCase() ?? '';
                return code.contains(lower) || den.contains(lower);
              }).toList();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text('Seleccionar ubicación destino',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Buscar por código o denominación',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          _onSearch('');
                        },
                      )
                    : null,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                isDense: true,
              ),
              onChanged: _onSearch,
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                    child: Text('Sin resultados',
                        style: TextStyle(color: Colors.grey))),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.4),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _filtered.length,
                  itemBuilder: (ctx, i) {
                    final slot = _filtered[i] as Map;
                    final code = slot['code']?.toString() ?? '';
                    final den = slot['denominacion']?.toString() ?? '';
                    final nave = slot['nave']?.toString() ?? '';
                    final pasillo = slot['pasillo']?.toString() ?? '';
                    final altura = slot['altura']?.toString() ?? '';
                    final profundidad = slot['profundidad']?.toString() ?? '';
                    return GestureDetector(
                      onTap: () => Navigator.of(context).pop(slot),
                      child: Container(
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
                            if (code.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(code,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey,
                                      letterSpacing: 0.5,
                                    )),
                              ),
                            if (den.isNotEmpty)
                              Text(den,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                if (nave.isNotEmpty)
                                  _InfoChip(label: 'Nave', value: nave),
                                if (pasillo.isNotEmpty)
                                  _InfoChip(label: 'Pasillo', value: pasillo),
                                if (altura.isNotEmpty)
                                  _InfoChip(label: 'Altura', value: altura),
                                if (profundidad.isNotEmpty)
                                  _InfoChip(
                                      label: 'Profundidad', value: profundidad),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: primary.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('Seleccionar',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: primary,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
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
              child: Icon(icon,
                  size: 16,
                  color: selected ? Colors.white : Colors.grey.shade600),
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
                  topLeft: Radius.circular(8), bottomLeft: Radius.circular(8))
              : const BorderRadius.only(
                  topRight: Radius.circular(8),
                  bottomRight: Radius.circular(8)),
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

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (status) {
      'pending' => (
          'Pendiente',
          const Color(0xFFFFF3CD),
          const Color(0xFF856404)
        ),
      'in_picking' => (
          'En picking',
          const Color(0xFFCFE2FF),
          const Color(0xFF084298)
        ),
      'completed' => (
          'Completado',
          const Color(0xFFD1E7DD),
          const Color(0xFF0A3622)
        ),
      'cancelled' => (
          'Cancelado',
          const Color(0xFFF8D7DA),
          const Color(0xFF842029)
        ),
      _ => (status, const Color(0xFFF0F0F0), const Color(0xFF666666)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
