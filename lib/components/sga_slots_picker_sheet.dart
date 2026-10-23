import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';

class SgaSlotsPickerSheet extends StatefulWidget {
  final dynamic warehouseId;
  final dynamic excludeSlotId;
  final String fetchingSlots;

  /// Ubicaciones preferentes del artículo (slot + `is_main`), ya filtradas
  /// por el backend. Se muestran arriba y se quitan del listado normal.
  final List<Map> preferredSlots;

  const SgaSlotsPickerSheet({
    super.key,
    required this.warehouseId,
    required this.fetchingSlots,
    this.excludeSlotId,
    this.preferredSlots = const [],
  });

  @override
  State<SgaSlotsPickerSheet> createState() => _SgaSlotsPickerSheetState();
}

class _SgaSlotsPickerSheetState extends State<SgaSlotsPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<dynamic> _slots = [];
  bool _loading = false;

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
      final buf = StringBuffer(
          // api/v1/sga/location/slots/dependency/return/
          widget.fetchingSlots);
      if (_searchCtrl.text.trim().isNotEmpty) {
        buf.write(
            '&search=${Uri.encodeQueryComponent(_searchCtrl.text.trim())}');
      }
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: buf.toString(),
        loader: false,
      );
      final pagination = res is Map ? res['data'] : null;
      final List data = (pagination is Map && pagination['data'] is List)
          ? pagination['data']
          : (res is Map && res['data'] is List ? res['data'] : []);
      if (mounted) setState(() => _slots = data);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openQrScanner() async {
    final scanned = await showDialog<String>(
      context: context,
      builder: (_) => const SgaQrScanDialog(),
    );
    if (scanned != null && scanned.trim().isNotEmpty) {
      _searchCtrl.text = scanned.trim();
      setState(() {});
      _debounce?.cancel();
      _fetch();
    }
  }

  /// Preferentes visibles: sin el slot excluido y, si hay búsqueda, filtradas
  /// en cliente por código o denominación.
  List<Map> _visiblePreferred() {
    final search = _searchCtrl.text.trim().toLowerCase();
    return widget.preferredSlots.where((s) {
      if (s['id'] == null) return false;
      if (widget.excludeSlotId != null &&
          s['id'].toString() == widget.excludeSlotId.toString()) {
        return false;
      }
      if (search.isEmpty) return true;
      final code = s['code']?.toString().toLowerCase() ?? '';
      final den = s['denominacion']?.toString().toLowerCase() ?? '';
      return code.contains(search) || den.contains(search);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final preferred = _visiblePreferred();
    final preferredIds =
        widget.preferredSlots.map((s) => s['id']?.toString()).toSet();
    final visibleSlots = _slots
        .where((s) =>
            (widget.excludeSlotId == null ||
                (s as Map)['id'] != widget.excludeSlotId) &&
            !preferredIds.contains((s as Map)['id']?.toString()))
        .toList();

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
            const Text(
              'Seleccionar ubicación',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Buscar por código',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                                _fetch();
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 14),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      setState(() {});
                      _debounce?.cancel();
                      _debounce = Timer(const Duration(seconds: 3), _fetch);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 42,
                  width: 42,
                  child: OutlinedButton(
                    onPressed: _openQrScanner,
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Icon(Icons.qr_code_scanner, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (preferred.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.star, size: 14, color: Colors.amber.shade700),
                  const SizedBox(width: 4),
                  Text('Ubicaciones preferentes',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700)),
                ],
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.25),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: preferred.length,
                  itemBuilder: (ctx, i) => _buildSlotItem(preferred[i],
                      isMain: preferred[i]['is_main'] == true ||
                          preferred[i]['is_main'] == 1),
                ),
              ),
              const SizedBox(height: 4),
              Text('Otras ubicaciones',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700)),
              const SizedBox(height: 6),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visibleSlots.isEmpty)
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
                  itemCount: visibleSlots.length,
                  itemBuilder: (ctx, i) =>
                      _buildSlotItem(visibleSlots[i] as Map),
                ),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  /// Tarjeta de un slot. [isMain] != null marca el slot como preferente
  /// (principal si es `true`).
  Widget _buildSlotItem(Map slot, {bool? isMain}) {
    final code = slot['code']?.toString() ?? '';
    final denominacion = slot['denominacion']?.toString() ?? '';
    final nave = slot['nave']?.toString() ?? '';
    final pasillo = slot['pasillo']?.toString() ?? '';
    final altura = slot['altura']?.toString() ?? '';
    final profundidad = slot['profundidad']?.toString() ?? '';
    final isPreferred = isMain != null;
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(slot),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: isPreferred ? Colors.amber.shade50 : Colors.white,
          border: Border.all(
              color:
                  isPreferred ? Colors.amber.shade200 : Colors.grey.shade200),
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
            if (code.isNotEmpty || isPreferred)
              Row(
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
                    ),
                  if (isPreferred) ...[
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(isMain == true ? Icons.star : Icons.star_border,
                              size: 14, color: Colors.amber.shade700),
                          const SizedBox(width: 2),
                          Text(isMain == true ? 'Principal' : 'Preferente',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.amber.shade800)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            if (denominacion.isNotEmpty)
              Text(denominacion,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (nave.isNotEmpty) _SlotChip(label: 'Nave', value: nave),
                if (pasillo.isNotEmpty)
                  _SlotChip(label: 'Pasillo', value: pasillo),
                if (altura.isNotEmpty)
                  _SlotChip(label: 'Altura', value: altura),
                if (profundidad.isNotEmpty)
                  _SlotChip(label: 'Profundidad', value: profundidad),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Diálogo de cámara que devuelve el primer código QR leído (o null si se
/// cierra). Lo usan el picker de slots y el alta de consumo directo.
class SgaQrScanDialog extends StatefulWidget {
  const SgaQrScanDialog({super.key});

  @override
  State<SgaQrScanDialog> createState() => _SgaQrScanDialogState();
}

class _SgaQrScanDialogState extends State<SgaQrScanDialog> {
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'slotQR');
  QRViewController? _ctrl;
  bool _scanned = false;

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  void _onQrCreated(QRViewController ctrl) {
    _ctrl = ctrl;
    ctrl.scannedDataStream.listen((data) {
      if (_scanned || data.code == null || data.code!.trim().isEmpty) return;
      _scanned = true;
      _ctrl?.pauseCamera();
      Navigator.of(context).pop(data.code!.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Escanear código QR',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 260,
                child: QRView(
                  key: _qrKey,
                  onQRViewCreated: _onQrCreated,
                  onPermissionSet: (ctrl, granted) {
                    if (!granted && mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Permiso de cámara denegado')),
                      );
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Apunta la cámara al código QR',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 8),
          ],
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
