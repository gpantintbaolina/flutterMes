import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_kit_scan_result.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/interfaces_frontend/sga_article_search.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

Color _stockColor(int quantity, int? minStock) {
  if (quantity == 0) return Colors.grey;
  if (minStock != null && minStock > 0 && quantity < minStock)
    return Colors.orange;
  return Colors.green;
}

class ArticleCodeSearchSheet extends StatefulWidget {
  const ArticleCodeSearchSheet({super.key});

  @override
  State<ArticleCodeSearchSheet> createState() => _ArticleCodeSearchSheetState();
}

class _ArticleCodeSearchSheetState extends State<ArticleCodeSearchSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _manualCtrl = TextEditingController();
  final FocusNode _manualFocus = FocusNode();

  bool _searching = false;
  bool _noResults = false;
  String _error = '';
  List<ArticleSearchResult> _results = [];

  /// Kits cuyo SKU coincide con el código (clave `kits` de la respuesta).
  List<Map<String, dynamic>> _kits = [];
  String _lastCode = '';

  bool _cameraPermissionDenied = false;
  bool _decodingImage = false;
  String _imageDecodeError = '';

  final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR_article_search');
  QRViewController? _qrController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    // Enfoca el campo manual al abrir el sheet (la pestaña Manual es la inicial)
    // para que el usuario pueda escribir/escanear sin un toque extra.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _manualFocus.requestFocus();
    });
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    if (_tabController.index == 1) {
      _qrController?.resumeCamera();
    } else {
      _qrController?.pauseCamera();
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    if (_tabController.index == 1) {
      _qrController?.resumeCamera();
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _manualCtrl.dispose();
    _manualFocus.dispose();
    _qrController?.dispose();
    super.dispose();
  }

  Future<void> _doSearch(String code) async {
    if (code.trim().isEmpty) return;
    setState(() {
      _searching = true;
      _results = [];
      _kits = [];
      _lastCode = code.trim();
      _error = '';
      _noResults = false;
      _imageDecodeError = '';
    });
    try {
      final response = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/search-by-code?code=${Uri.encodeComponent(code.trim())}',
        loader: false,
      );
      if (!mounted) return;
      final rawData = response is Map ? response['data'] : null;
      final data = rawData is List ? rawData : [];
      final results = data
          .map((e) => ArticleSearchResult.fromJson(e as Map<String, dynamic>))
          .toList();
      final kits = sgaKitsFromSearchResponse(response);
      setState(() {
        _results = results;
        _kits = kits;
        _noResults = results.isEmpty && kits.isEmpty;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(
          () => _error = errorMessage(e)?.toString() ?? 'Error desconocido');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _pickAndDecodeImage() async {
    setState(() => _imageDecodeError = '');
    final image = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (image == null) return;
    setState(() => _decodingImage = true);
    final barcodeScanner = BarcodeScanner();
    try {
      final inputImage = InputImage.fromFilePath(image.path);
      final barcodes = await barcodeScanner.processImage(inputImage);
      if (!mounted) return;
      if (barcodes.isEmpty || (barcodes.first.rawValue ?? '').isEmpty) {
        setState(
            () => _imageDecodeError = 'No se pudo leer el código de la imagen');
      } else {
        await _doSearch(barcodes.first.rawValue!);
      }
    } catch (_) {
      if (mounted)
        setState(
            () => _imageDecodeError = 'No se pudo leer el código de la imagen');
    } finally {
      await barcodeScanner.close();
      if (mounted) setState(() => _decodingImage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final screenHeight = MediaQuery.of(context).size.height;

    return SizedBox(
      height: screenHeight * 0.9,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.qr_code_scanner, color: primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Buscar artículo por código',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            labelColor: primaryColor,
            tabs: const [
              Tab(icon: Icon(Icons.keyboard), text: 'Manual'),
              Tab(icon: Icon(Icons.camera_alt), text: 'Cámara'),
              Tab(icon: Icon(Icons.image_search), text: 'Imagen'),
            ],
          ),
          SizedBox(
            height: 260,
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildManualTab(),
                _buildCameraTab(primaryColor),
                _buildImageTab(primaryColor),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildResults(primaryColor)),
        ],
      ),
    );
  }

  Widget _buildManualTab() {
    final enabled = _manualCtrl.text.trim().isNotEmpty && !_searching;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _manualCtrl,
              focusNode: _manualFocus,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Introduce SKU o código escaneado…',
                prefixIcon: Icon(Icons.qr_code),
                border: OutlineInputBorder(),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              ),
              onSubmitted: (v) => _doSearch(v),
              textInputAction: TextInputAction.search,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed:
                  enabled ? () => _doSearch(_manualCtrl.text.trim()) : null,
              child: _searching
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Buscar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraTab(Color primaryColor) {
    if (_cameraPermissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.no_photography_outlined, size: 48, color: Colors.grey),
              SizedBox(height: 12),
              Text(
                'Permiso de cámara denegado.\nActívalo en los ajustes del dispositivo.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: QRView(
                key: _qrKey,
                onQRViewCreated: (ctrl) {
                  _qrController = ctrl;
                  ctrl.scannedDataStream.listen((scanData) {
                    final code = scanData.code ?? '';
                    if (code.isNotEmpty && !_searching) {
                      _doSearch(code);
                      ctrl.pauseCamera();
                    }
                  });
                },
                onPermissionSet: (ctrl, granted) {
                  if (!granted && mounted) {
                    setState(() => _cameraPermissionDenied = true);
                  }
                },
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              ElevatedButton.icon(
                onPressed: () => _qrController?.resumeCamera(),
                icon: const Icon(Icons.qr_code_scanner, size: 18),
                label: const Text('Reescanear'),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: () async {
                  final hasFlash = await _qrController?.getFlashStatus();
                  if (hasFlash != null) {
                    await _qrController?.toggleFlash();
                    if (mounted) setState(() {});
                  }
                },
                icon: const Icon(Icons.flash_on, size: 18),
                label: const Text('Flash'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildImageTab(Color primaryColor) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_decodingImage) ...[
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            const Text('Leyendo código…', style: TextStyle(color: Colors.grey)),
          ] else ...[
            InkWell(
              onTap: _pickAndDecodeImage,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 20, horizontal: 32),
                decoration: BoxDecoration(
                  border: Border.all(color: primaryColor, width: 2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(Icons.add_photo_alternate_outlined,
                        size: 48, color: primaryColor),
                    const SizedBox(height: 8),
                    Text(
                      'Seleccionar imagen',
                      style: TextStyle(
                          color: primaryColor, fontWeight: FontWeight.w600),
                    ),
                    const Text(
                      'con código QR o barcode',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            if (_imageDecodeError.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.warning_amber,
                      color: Colors.orange, size: 18),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _imageDecodeError,
                      style: const TextStyle(color: Colors.orange),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildResults(Color primaryColor) {
    if (_searching) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            border: Border.all(color: Colors.red),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, color: Colors.red),
              const SizedBox(width: 8),
              Expanded(
                  child:
                      Text(_error, style: const TextStyle(color: Colors.red))),
            ],
          ),
        ),
      );
    }
    if (_noResults) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Text(
              'No se encontraron artículos para ese código',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }
    if (_results.isEmpty && _kits.isEmpty) return const SizedBox.shrink();
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        ..._results.map((r) => _ArticleResultCard(result: r)),
        // Sin artículo pero con kit: se muestra el kit (receta y stock por
        // hueco) y se puede trasladar desde aquí.
        ..._kits.map((k) => SgaKitScanResultCard(
              result: k,
              onTransferred: () => _doSearch(_lastCode),
            )),
      ],
    );
  }
}

class _ArticleResultCard extends StatelessWidget {
  final ArticleSearchResult result;
  const _ArticleResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final article = result.article;
    final primary = Theme.of(context).colorScheme.primary;
    final isActive = article.status.toLowerCase() == 'active';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: primary.withOpacity(0.08),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          article.shortDesc,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        if (article.skuCode != null)
                          Text(
                            article.skuCode!,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isActive
                          ? Colors.green.shade100
                          : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isActive ? 'Activo' : 'Inactivo',
                      style: TextStyle(
                        fontSize: 11,
                        color: isActive
                            ? Colors.green.shade700
                            : Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (article.category != null)
                    _InfoRow(
                      icon: Icons.category_outlined,
                      label: 'Categoría',
                      value: article.category!.name,
                    ),
                  if (result.matchType == 'provider_code' &&
                      result.provider != null)
                    _InfoRow(
                      icon: Icons.business_outlined,
                      label: 'Proveedor',
                      value: result.provider!.businessName,
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'Stock por almacén:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final stock in result.warehouseStocks)
                        _StockChip(stock: stock, minStock: article.minStock),
                    ],
                  ),
                  if (result.slotStocks.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Ubicaciones:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < result.slotStocks.length; i++)
                            _SlotStockRow(
                              slot: result.slotStocks[i],
                              showDivider: i < result.slotStocks.length - 1,
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Padding(
            //   padding: const EdgeInsets.only(right: 8, bottom: 4),
            //   child: Align(
            //     alignment: Alignment.centerRight,
            //     child: TextButton.icon(
            //       onPressed: () {
            //         ScaffoldMessenger.of(context).showSnackBar(
            //           const SnackBar(
            //             content: Text('Ficha de artículo — próximamente'),
            //           ),
            //         );
            //       },
            //       icon: const Icon(Icons.open_in_new, size: 16),
            //       label: const Text('Ver ficha'),
            //     ),
            //   ),
            // ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey),
          const SizedBox(width: 6),
          Text('$label: ',
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Flexible(child: Text(value, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

/// Fila de una ubicación: slot (y denominación), almacén, centro de coste,
/// zona y cantidad.
class _SlotStockRow extends StatelessWidget {
  final ArticleSlotStock slot;
  final bool showDivider;
  const _SlotStockRow({required this.slot, required this.showDivider});

  String _qty(num q) =>
      q == q.roundToDouble() ? q.toInt().toString() : q.toString();

  @override
  Widget build(BuildContext context) {
    final meta = <String>[
      slot.warehouseName ?? 'Sin almacén',
      (slot.costCenter?.isNotEmpty ?? false)
          ? 'CC ${slot.costCenter}'
          : 'Sin centro de coste',
      if (slot.dependencyName?.isNotEmpty ?? false) slot.dependencyName!,
    ];
    final title = [
      slot.slotCode ?? '—',
      if (slot.slotDenominacion?.isNotEmpty ?? false) slot.slotDenominacion!,
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: Colors.grey.shade200))
            : null,
      ),
      child: Row(
        children: [
          const Icon(Icons.place_outlined, size: 14, color: Colors.redAccent),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
                Text(meta.join(' · '),
                    style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(_qty(slot.quantity),
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.green.shade800)),
        ],
      ),
    );
  }
}

class _StockChip extends StatelessWidget {
  final ArticleWarehouseStock stock;
  final int? minStock;
  const _StockChip({required this.stock, required this.minStock});

  @override
  Widget build(BuildContext context) {
    final color = _stockColor(stock.stockQuantity, minStock);
    final darkColor = HSLColor.fromColor(color).withLightness(0.3).toColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(backgroundColor: color, radius: 4),
          const SizedBox(width: 5),
          Text(
            '${stock.warehouseName ?? 'Almacén ${stock.warehouseId}'}: ${stock.stockQuantity}',
            style: TextStyle(fontSize: 11, color: darkColor),
          ),
        ],
      ),
    );
  }
}
