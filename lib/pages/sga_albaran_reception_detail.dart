import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_qr_label_printer.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/services/httpClient.dart';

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
    final List images = _parseImagesReport(_detail!['images_report']);
    final int imagesCount = images.length;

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
                  children: images
                      .map((img) => _buildImageThumb(context, img))
                      .toList(),
                ),
        ),
      ],
    );
  }

  List _parseImagesReport(dynamic raw) {
    if (raw is List) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) return decoded;
      } catch (_) {}
    }
    return [];
  }

  String? _imagePath(dynamic img) {
    if (img is! String && img is! Map) return null;
    final raw = img is Map ? (img['url'] ?? img['path'] ?? '') : img;
    if (raw is! String) return null;
    final path = raw.trim();
    return path.isEmpty ? null : path;
  }

  Widget _buildImageThumb(BuildContext context, dynamic img) {
    final path = _imagePath(img);
    if (path == null) return const SizedBox.shrink();
    final url = urlDoc(url: path, context: context);
    return GestureDetector(
      onTap: () => _openImagePreview(url),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.network(
          url,
          width: 90,
          height: 90,
          fit: BoxFit.cover,
          loadingBuilder: (_, child, progress) {
            if (progress == null) return child;
            return Container(
              width: 90,
              height: 90,
              color: Colors.grey.shade200,
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          },
          errorBuilder: (_, __, ___) => Container(
            width: 90,
            height: 90,
            color: Colors.grey.shade200,
            child: const Icon(Icons.broken_image_outlined, color: Colors.grey),
          ),
        ),
      ),
    );
  }

  void _openImagePreview(String url) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.of(ctx).pop(),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Container(
                    padding: const EdgeInsets.all(24),
                    color: Colors.white,
                    child: const Icon(Icons.broken_image_outlined,
                        color: Colors.grey, size: 48),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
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
    final copies = await SgaQrCopiesDialog.show(context, desc: desc);
    if (copies == null || copies <= 0) return;
    final articleId = line['article_id']?.toString() ??
        line['product_code']?.toString() ??
        line['sku']?.toString() ??
        line['id']?.toString() ??
        '';
    await printSgaQrLabel(
      articleId: articleId,
      desc: desc,
      nPedido: nPedido,
      copies: copies,
      longDesc: longDesc,
      receptionDate: receptionDate,
      idAlbaran: idAlbaran,
      slot: slot,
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
