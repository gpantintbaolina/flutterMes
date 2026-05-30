import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

class SgaAlbaranReceptionDetail extends StatefulWidget {
  final int id;
  final Map? preloadedData;

  const SgaAlbaranReceptionDetail({
    super.key,
    required this.id,
    this.preloadedData,
  });

  @override
  State<SgaAlbaranReceptionDetail> createState() =>
      _SgaAlbaranReceptionDetailState();
}

class _SgaAlbaranReceptionDetailState extends State<SgaAlbaranReceptionDetail> {
  Map? _detail;
  bool _loading = true;

  static const Map<String, String> _statusLabels = {
    'processed': 'Procesado',
    'pending': 'Pendiente',
    'partial': 'Parcial',
  };

  static const Map<String, Color> _statusColors = {
    'processed': Colors.green,
    'pending': Colors.orange,
    'partial': Colors.indigo,
  };

  static const Map<String, String> _lineStatusLabels = {
    'validated': 'Validado',
    'pending': 'Pendiente',
  };

  static const Map<String, Color> _lineStatusColors = {
    'validated': Colors.green,
    'pending': Colors.orange,
  };

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    try {
      final response = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/albaran/receptions/${widget.id}',
        loader: false,
      );
      if (mounted) {
        setState(() {
          _detail = response is Map ? response['data'] ?? response : null;
          _loading = false;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.message ?? 'Error al cargar'));
        setState(() => _loading = false);
      }
    }
  }

  String _label(String? status, Map<String, String> labels) =>
      labels[status] ?? status ?? '–';

  Color _color(String? status, Map<String, Color> colors) =>
      colors[status] ?? Colors.grey;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        if (_loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_detail == null) {
          return const Center(
              child: TextSingleComponent(textContent: 'Sin datos'));
        }
        return _buildContent(scrollController);
      },
    );
  }

  Widget _buildContent(ScrollController scrollController) {
    final status = _detail!['status']?.toString();
    final headerColor = _color(status, _statusColors);
    final idAlbaran = _detail!['id_albaran']?.toString() ?? '–';
    final receptionDate = _detail!['reception_date']?.toString() ?? '–';
    final warehouseRaw = _detail!['warehouse'];
    final warehouse = warehouseRaw is Map
        ? warehouseRaw['name']?.toString() ?? '–'
        : warehouseRaw?.toString() ?? '–';
    final nPedido = _detail!['n_pedido']?.toString() ?? '–';
    final provider = _detail!['provider_name']?.toString() ??
        _detail!['provider']?.toString() ??
        '–';
    final linesTotal = _detail!['lines_total']?.toString() ?? '–';
    final linesPending = _detail!['lines_pending']?.toString() ?? '0';
    final List lines = _detail!['lines'] ?? [];
    final List images = _detail!['images'] ?? [];
    final int imagesCount = _detail!['images_count'] is int
        ? _detail!['images_count']
        : images.length;

    return Column(
      children: [
        _buildHeader(headerColor, idAlbaran, receptionDate, status),
        Expanded(
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoCards(
                    warehouse, nPedido, provider, linesTotal, linesPending),
                const SizedBox(height: 16),
                _buildPhotosSection(imagesCount, images),
                const SizedBox(height: 16),
                _buildLinesSection(lines, nPedido),
              ],
            ),
          ),
        ),
        _buildFooter(),
      ],
    );
  }

  Widget _buildHeader(
      Color color, String idAlbaran, String date, String? status) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.assignment, color: Colors.white, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TitleComponent(
                  textContent: 'Albarán $idAlbaran',
                  colorString: Colors.white,
                  size: 18,
                ),
                TextSingleComponent(
                  textContent: date,
                  colorString: Colors.white70,
                  size: 13,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white54),
            ),
            child: TextSingleComponent(
              textContent: _label(status, _statusLabels),
              colorString: Colors.white,
              fontWeight: FontWeight.bold,
              size: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCards(String warehouse, String nPedido, String provider,
      String linesTotal, String linesPending) {
    return Column(
      children: [
        Row(
          children: [
            _infoCard(Icons.warehouse_outlined, 'Almacén', warehouse),
            const SizedBox(width: 8),
            _infoCard(Icons.receipt_long_outlined, 'Nº Pedido', nPedido),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _infoCard(Icons.local_shipping_outlined, 'Proveedor', provider),
            const SizedBox(width: 8),
            _infoCard(Icons.list_alt_outlined, 'Líneas',
                '$linesTotal total / $linesPending pend.'),
          ],
        ),
      ],
    );
  }

  Widget _infoCard(IconData icon, String label, String value) {
    return Expanded(
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Icon(icon,
                  color: Theme.of(context).colorScheme.primary, size: 20),
              const SizedBox(height: 4),
              TextSingleComponent(
                textContent: label,
                colorString: Colors.grey,
                size: 11,
              ),
              TextSingleComponent(
                textContent: value,
                fontWeight: FontWeight.bold,
                size: 12,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotosSection(int count, List images) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.camera_alt_outlined, size: 18, color: Colors.red),
            const SizedBox(width: 6),
            const TextSingleComponent(
              textContent: 'Fotografías',
              fontWeight: FontWeight.bold,
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextSingleComponent(
                textContent: '$count',
                size: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: count == 0
              ? Row(
                  children: [
                    Icon(Icons.image_not_supported_outlined,
                        color: Colors.grey.shade400, size: 18),
                    const SizedBox(width: 8),
                    TextSingleComponent(
                      textContent: 'Sin fotografías adjuntas.',
                      colorString: Colors.grey.shade500,
                    ),
                  ],
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: images.map((img) => _buildImageThumb(img)).toList(),
                ),
        ),
      ],
    );
  }

  Widget _buildImageThumb(dynamic img) {
    final url = img is Map ? (img['url'] ?? img['path'] ?? '') : img.toString();
    if (url.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        url,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: 72,
          height: 72,
          color: Colors.grey.shade200,
          child: const Icon(Icons.broken_image_outlined, color: Colors.grey),
        ),
      ),
    );
  }

  Widget _buildLinesSection(List lines, String nPedido) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.view_list,
                size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 6),
            const TextSingleComponent(
              textContent: 'Líneas del albarán',
              fontWeight: FontWeight.bold,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (lines.isEmpty)
          const TextSingleComponent(
            textContent: 'Sin líneas registradas.',
            colorString: Colors.grey,
          )
        else
          _buildLinesTable(lines, nPedido),
      ],
    );
  }

  Widget _buildLinesTable(List lines, String nPedido) {
    return Column(
      children:
          lines.map<Widget>((line) => _buildLineRow(line, nPedido)).toList(),
    );
  }

  Widget _buildLineRow(dynamic line, String nPedido) {
    if (line is! Map) return const SizedBox.shrink();
    final sku = line['sku_code']?.toString() ??
        line['product_code']?.toString() ??
        line['sku']?.toString() ??
        '–';
    final desc = line['short_desc']?.toString() ??
        line['description']?.toString() ??
        '–';
    final qty = line['quantity_validated']?.toString() ??
        line['quantity']?.toString() ??
        '–';
    final price =
        line['unit_price']?.toString() ?? line['price']?.toString() ?? '–';
    final slotRaw = line['slot'];
    final slot = slotRaw is Map
        ? slotRaw['code']?.toString() ?? slotRaw['name']?.toString() ?? '–'
        : slotRaw?.toString() ?? '–';
    final lineStatus = line['status']?.toString();
    final obs = line['observations']?.toString() ?? '–';
    final longDesc = line['long_desc']?.toString() ?? '';
    final receptionDate = _detail!['reception_date']?.toString() ?? '–';
    final idAlbaran = _detail!['id_albaran']?.toString() ?? '–';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: TextSingleComponent(
                    textContent: sku,
                    fontWeight: FontWeight.bold,
                    size: 13,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _statusBadge(
                        lineStatus, _lineStatusLabels, _lineStatusColors),
                    const SizedBox(width: 4),
                    SizedBox(
                      height: 28,
                      width: 28,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: Icon(Icons.print_outlined,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary),
                        tooltip: 'Imprimir etiqueta QR',
                        onPressed: () => _showPrintQrDialog(line, nPedido, desc,
                            longDesc: longDesc,
                            receptionDate: receptionDate,
                            idAlbaran: idAlbaran,
                            slot: slot),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextSingleComponent(textContent: desc, size: 13),
            const SizedBox(height: 6),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _labelValue('Cant.', qty),
                _labelValue('P. Unit.', price),
                _labelValue('Slot', slot),
                _labelValue('Obs.', obs),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPrintQrDialog(
    dynamic line,
    String nPedido,
    String desc, {
    String longDesc = '',
    String receptionDate = '–',
    String idAlbaran = '–',
    String slot = '–',
  }) async {
    final copies = await showDialog<int>(
      context: context,
      builder: (ctx) => _PrintCopiesDialog(desc: desc),
    );
    if (copies != null && copies > 0) {
      _printLineQr(line, nPedido, desc, copies,
          longDesc: longDesc,
          receptionDate: receptionDate,
          idAlbaran: idAlbaran,
          slot: slot);
    }
  }

  Future<void> _printLineQr(
    dynamic line,
    String nPedido,
    String desc,
    int copies, {
    String longDesc = '',
    String receptionDate = '–',
    String idAlbaran = '–',
    String slot = '–',
  }) async {
    final articleId = line['article_id']?.toString() ??
        line['product_code']?.toString() ??
        line['sku']?.toString() ??
        line['id']?.toString() ??
        '';
    final qrData = '$articleId|$nPedido';
    final qrContent = qrData.isEmpty ? nPedido : qrData;

    final qrPainter = QrPainter(
      data: qrContent,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      color: const ui.Color(0xFF000000),
      emptyColor: const ui.Color(0xFFFFFFFF),
    );
    final imageData = await qrPainter.toImageData(512);
    if (imageData == null) return;
    final qrBytes = imageData.buffer.asUint8List();

    const footerText = 'Este QR únicamente puede compartirse entre artículos '
        'con el mismo código y el mismo número de albarán.';
    final footerStyle = pw.TextStyle(fontSize: 7, color: PdfColors.grey600);

    await Printing.layoutPdf(
      onLayout: (_) async {
        final pdf = pw.Document();
        final img = pw.MemoryImage(qrBytes);

        if (copies == 1) {
          // ── 1 copia: A5 con layout completo ──────────────────────
          pdf.addPage(pw.Page(
            pageFormat: PdfPageFormat.a5,
            margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            build: (ctx) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Center(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border:
                          pw.Border.all(color: PdfColors.grey300, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Image(img, width: 150, height: 150),
                  ),
                ),
                pw.SizedBox(height: 18),
                pw.Center(
                  child: pw.Text(
                    articleId.isEmpty ? '–' : articleId,
                    style: pw.TextStyle(
                        fontSize: 16, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                if (desc.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Center(
                    child: pw.Text(
                      desc,
                      style:
                          pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                      textAlign: pw.TextAlign.center,
                      maxLines: 2,
                    ),
                  ),
                ],
                pw.SizedBox(height: 14),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      pw.Text('Nº Pedido: ',
                          style: pw.TextStyle(
                              fontSize: 9,
                              color: PdfColors.grey600,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text(nPedido,
                          style: pw.TextStyle(
                              fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey50,
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(color: PdfColors.grey200, width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (longDesc.isNotEmpty) ...[
                        pw.Text('Descripción larga',
                            style: pw.TextStyle(
                                fontSize: 6.5,
                                color: PdfColors.grey600,
                                fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 2),
                        pw.Text(longDesc, style: pw.TextStyle(fontSize: 8)),
                        pw.SizedBox(height: 6),
                      ],
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text('Albarán',
                                    style: pw.TextStyle(
                                        fontSize: 6.5,
                                        color: PdfColors.grey600,
                                        fontWeight: pw.FontWeight.bold)),
                                pw.SizedBox(height: 1),
                                pw.Text(idAlbaran,
                                    style: pw.TextStyle(
                                        fontSize: 8,
                                        fontWeight: pw.FontWeight.bold)),
                              ],
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text('Fecha recepción',
                                    style: pw.TextStyle(
                                        fontSize: 6.5,
                                        color: PdfColors.grey600,
                                        fontWeight: pw.FontWeight.bold)),
                                pw.SizedBox(height: 1),
                                pw.Text(receptionDate,
                                    style: pw.TextStyle(
                                        fontSize: 8,
                                        fontWeight: pw.FontWeight.bold)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (slot != '–') ...[
                        pw.SizedBox(height: 6),
                        pw.Text('Ubicación preferente',
                            style: pw.TextStyle(
                                fontSize: 6.5,
                                color: PdfColors.grey600,
                                fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 1),
                        pw.Text(slot,
                            style: pw.TextStyle(
                                fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      ],
                    ],
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(7),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey50,
                    borderRadius: pw.BorderRadius.circular(3),
                    border: pw.Border.all(color: PdfColors.grey200, width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Contenido del QR',
                          style: pw.TextStyle(
                              fontSize: 6.5,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey600)),
                      pw.SizedBox(height: 3),
                      pw.Text(qrContent,
                          style: pw.TextStyle(
                              fontSize: 8, color: PdfColors.grey800)),
                    ],
                  ),
                ),
                pw.Spacer(),
                pw.Container(
                    height: 0.5,
                    color: PdfColors.grey300,
                    margin: const pw.EdgeInsets.symmetric(vertical: 8)),
                pw.Text(footerText,
                    style: footerStyle, textAlign: pw.TextAlign.center),
              ],
            ),
          ));
        } else {
          // ── Varias copias: cuadrícula 2×3 en A4 ─────────────────
          const cols = 2;
          const rowsPerPage = 4;
          const labelsPerPage = cols * rowsPerPage;

          int processed = 0;
          while (processed < copies) {
            final pageCount = (copies - processed).clamp(0, labelsPerPage);
            final gridRows = <pw.Widget>[];

            for (int r = 0; r < rowsPerPage; r++) {
              final leftIdx = r * cols;
              if (leftIdx >= pageCount) break;
              final hasRight = leftIdx + 1 < pageCount;

              if (gridRows.isNotEmpty) {
                gridRows.add(pw.SizedBox(height: 8));
              }
              gridRows.add(pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: _buildCompactQrCell(
                        img, articleId, desc, nPedido, qrContent,
                        longDesc: longDesc,
                        receptionDate: receptionDate,
                        idAlbaran: idAlbaran,
                        slot: slot),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    child: hasRight
                        ? _buildCompactQrCell(
                            img, articleId, desc, nPedido, qrContent,
                            longDesc: longDesc,
                            receptionDate: receptionDate,
                            idAlbaran: idAlbaran,
                            slot: slot)
                        : pw.SizedBox(),
                  ),
                ],
              ));
            }

            pdf.addPage(pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin:
                  const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              build: (ctx) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  ...gridRows,
                  pw.Spacer(),
                  pw.Container(
                      height: 0.5,
                      color: PdfColors.grey300,
                      margin: const pw.EdgeInsets.symmetric(vertical: 6)),
                  pw.Text(footerText,
                      style: footerStyle, textAlign: pw.TextAlign.center),
                ],
              ),
            ));
            processed += pageCount;
          }
        }

        return pdf.save();
      },
    );
  }

  pw.Widget _buildCompactQrCell(
    pw.MemoryImage img,
    String articleId,
    String desc,
    String nPedido,
    String qrContent, {
    String longDesc = '',
    String receptionDate = '–',
    String idAlbaran = '–',
    String slot = '–',
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Center(child: pw.Image(img, width: 80, height: 80)),
          pw.SizedBox(height: 5),
          pw.Center(
            child: pw.Text(
              articleId.isEmpty ? '–' : articleId,
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
              textAlign: pw.TextAlign.center,
            ),
          ),
          if (desc.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Center(
              child: pw.Text(
                desc,
                style: pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
                textAlign: pw.TextAlign.center,
                maxLines: 1,
              ),
            ),
          ],
          pw.SizedBox(height: 5),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Center(
              child: pw.Text(
                'Nº Pedido: $nPedido',
                style:
                    pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ),
          pw.SizedBox(height: 4),
          if (idAlbaran != '–') ...[
            pw.Text(
              'Alb: $idAlbaran',
              style: pw.TextStyle(
                  fontSize: 6,
                  color: PdfColors.grey700,
                  fontWeight: pw.FontWeight.bold),
              textAlign: pw.TextAlign.center,
            ),
            pw.SizedBox(height: 2),
          ],
          if (receptionDate != '–') ...[
            pw.Text(
              'Fecha: $receptionDate',
              style: pw.TextStyle(fontSize: 6, color: PdfColors.grey600),
              textAlign: pw.TextAlign.center,
            ),
            pw.SizedBox(height: 2),
          ],
          if (slot != '–') ...[
            pw.Text(
              'Ubic: $slot',
              style: pw.TextStyle(fontSize: 6, color: PdfColors.grey600),
              textAlign: pw.TextAlign.center,
            ),
            pw.SizedBox(height: 2),
          ],
          pw.Text(
            qrContent,
            style: pw.TextStyle(fontSize: 5.5, color: PdfColors.grey500),
            textAlign: pw.TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(
      String? status, Map<String, String> labels, Map<String, Color> colors) {
    final color = _color(status, colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: TextSingleComponent(
        textContent: _label(status, labels),
        colorString: color,
        size: 12,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _labelValue(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextSingleComponent(
          textContent: '$label: ',
          colorString: Colors.grey,
          size: 12,
        ),
        TextSingleComponent(
          textContent: value,
          size: 12,
          fontWeight: FontWeight.w500,
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(
        width: double.infinity,
        child: TextButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
          label: const Text('Cerrar'),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }
}

class _PrintCopiesDialog extends StatefulWidget {
  final String desc;
  const _PrintCopiesDialog({required this.desc});

  @override
  State<_PrintCopiesDialog> createState() => _PrintCopiesDialogState();
}

class _PrintCopiesDialogState extends State<_PrintCopiesDialog> {
  int _copies = 1;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setCopies(int val) {
    if (val < 1) return;
    setState(() {
      _copies = val;
      _controller.text = '$val';
      _controller.selection =
          TextSelection.collapsed(offset: _controller.text.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Imprimir etiqueta QR'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.desc.isNotEmpty)
            Text(widget.desc,
                style: const TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 16),
          const Text('Número de copias',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: _copies > 1 ? () => _setCopies(_copies - 1) : null,
              ),
              SizedBox(
                width: 64,
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    if (n != null && n >= 1) setState(() => _copies = n);
                  },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => _setCopies(_copies + 1),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.print),
          label: const Text('Imprimir'),
          onPressed: () => Navigator.of(context).pop(_copies),
        ),
      ],
    );
  }
}
