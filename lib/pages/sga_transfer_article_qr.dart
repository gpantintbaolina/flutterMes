import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaTransferArticleQr extends StatefulWidget {
  const SgaTransferArticleQr({super.key});

  @override
  State<SgaTransferArticleQr> createState() => _SgaTransferArticleQrState();
}

class _SgaTransferArticleQrState extends State<SgaTransferArticleQr> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  int _currentStep = 0;
  bool _loading = false;
  List<Map<String, dynamic>>? _validation;

  String _mode = 'pegar';
  final TextEditingController _idController = TextEditingController();

  final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? _qrController;
  Barcode? _qrResult;

  // ── Estado de modo "faltaron artículos" por kit ──
  final Set<dynamic> _kitMissingMode = {};
  final Map<dynamic, Map<dynamic, TextEditingController>>
      _kitMissingControllers = {};

  @override
  void initState() {
    super.initState();
  }

  @override
  void reassemble() {
    super.reassemble();
    if (_mode == 'escanear') {
      _qrController?.resumeCamera();
    }
  }

  @override
  void dispose() {
    _qrController?.dispose();
    _idController.dispose();
    for (final ctrlMap in _kitMissingControllers.values) {
      for (final c in ctrlMap.values) c.dispose();
    }
    super.dispose();
  }

  void _onQRViewCreated(QRViewController controller) {
    _qrController = controller;
    controller.scannedDataStream.listen((scanData) {
      setState(() => _qrResult = scanData);
      _qrController?.pauseCamera();
    });
  }

  Future<void> _validateAndNext() async {
    final id = _mode == 'escanear'
        ? (_qrResult?.code ?? '')
        : _idController.text.trim();
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingrese o escanee un ID válido')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/group/$id',
        loader: false,
      );
      if (!mounted) return;
      final List<dynamic> preres = res['data'];
      setState(() {
        _validation = preres.cast<Map<String, dynamic>>();
        _currentStep = 1;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo validar: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Map?> _pickReceptionSlot(dynamic warehouseId) {
    return showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ReceptionSlotPickerSheet(warehouseId: warehouseId),
    );
  }

  Future<void> _promptMissing(String transferId,
      {required int maxQty, required Map<String, dynamic> item}) async {
    final ctrl = TextEditingController(text: maxQty.toString());
    final formKey = GlobalKey<FormState>();
    String? savedText;
    final primary = Theme.of(context).colorScheme.primary;
    final article = item['article'];
    final desc =
        (article is Map) ? (article['short_desc']?.toString() ?? '') : '';
    final code = (article is Map)
        ? (article['sku_code']?.toString() ??
            article['code_sku']?.toString() ??
            '')
        : '';
    int currentQty = maxQty;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.inventory_2_outlined,
                    color: Colors.orange.shade700, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child:
                    Text('Faltaron artículos', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (code.isNotEmpty || desc.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      border: Border.all(color: Colors.grey.shade200),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (code.isNotEmpty)
                          Text(code,
                              style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w600)),
                        if (desc.isNotEmpty)
                          Text(desc,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Text('Cantidad recibida',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _DialogQtyBtn(
                      icon: Icons.remove,
                      enabled: currentQty > 0,
                      primary: primary,
                      onTap: () => setDialog(() {
                        if (currentQty > 0) {
                          currentQty--;
                          ctrl.text = currentQty.toString();
                        }
                      }),
                    ),
                    Expanded(
                      child: TextFormField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                          isDense: true,
                        ),
                        onChanged: (v) {
                          final n = int.tryParse(v);
                          if (n != null) {
                            setDialog(() => currentQty = n.clamp(0, maxQty));
                          }
                        },
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 0) return 'Número inválido';
                          if (n > maxQty) return 'Máx $maxQty';
                          return null;
                        },
                      ),
                    ),
                    _DialogQtyBtn(
                      icon: Icons.add,
                      enabled: currentQty < maxQty,
                      primary: primary,
                      onTap: () => setDialog(() {
                        if (currentQty < maxQty) {
                          currentQty++;
                          ctrl.text = currentQty.toString();
                        }
                      }),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Máximo: $maxQty unidades',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (formKey.currentState?.validate() != true) return;
                      savedText = ctrl.text;
                      Navigator.of(ctx).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Continuar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (savedText == null || !mounted) return;

    final slot = await _pickReceptionSlot(item['id_warehouse_to']);
    if (slot == null || !mounted) return;

    await _updateGroupState(6, transferId,
        saved: savedText!, slotId: slot['id']);
  }

  Future<void> _updateGroupState(int state, String transferId,
      {String saved = '0', dynamic slotId}) async {
    if (transferId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID de transferencia no disponible')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final map = <String, dynamic>{
        'status_id': state.toInt(),
        'saved': saved,
      };
      if (slotId != null) map['slot_id'] = slotId;
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/group/$transferId',
        jsonData: FormData.fromMap(map),
        loader: false,
      );
      if (!mounted) return;
      await _validateAndNext();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo actualizar: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      goBack: true,
      codeTitle: 'Transferencias SGA',
      widgetList: [
        if (_loading) const LinearProgressIndicator(),
        Stepper(
          currentStep: _currentStep,
          physics: const NeverScrollableScrollPhysics(),
          controlsBuilder: (ctx, details) {
            if (_currentStep == 0) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    ElevatedButton(
                      onPressed: _loading ? null : _validateAndNext,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Continuar'),
                    ),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          },
          steps: [
            _buildStep0(primary),
            _buildStep1(primary),
          ],
        ),
      ],
    );
  }

  Step _buildStep0(Color primary) {
    return Step(
      title: const Text('Identificar transferencia'),
      isActive: _currentStep >= 0,
      state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _ModeCard(
                  title: 'Pegar ID',
                  subtitle: 'Introducir manualmente',
                  icon: Icons.content_paste_outlined,
                  selected: _mode == 'pegar',
                  primary: primary,
                  onTap: () async {
                    setState(() => _mode = 'pegar');
                    await _qrController?.stopCamera();
                    _qrResult = null;
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeCard(
                  title: 'Escanear QR',
                  subtitle: 'Con la cámara',
                  icon: Icons.qr_code_scanner,
                  selected: _mode == 'escanear',
                  primary: primary,
                  onTap: () async {
                    setState(() => _mode = 'escanear');
                    await _qrController?.resumeCamera();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_mode == 'pegar') ...[
            TextFormField(
              controller: _idController,
              decoration: InputDecoration(
                labelText: 'ID de transferencia',
                prefixIcon: const Icon(Icons.tag, size: 20),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                isDense: true,
              ),
            ),
          ] else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 260,
                child: QRView(
                  key: _qrKey,
                  onQRViewCreated: _onQRViewCreated,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_qrResult != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.07),
                  border: Border.all(color: primary.withOpacity(0.28)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: primary, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _qrResult!.code ?? '',
                        style: TextStyle(
                            color: primary,
                            fontSize: 12.5,
                            fontFamily: 'monospace'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() => _qrResult = null);
                        _qrController?.resumeCamera();
                      },
                      child: Icon(Icons.refresh, color: primary, size: 16),
                    ),
                  ],
                ),
              )
            else
              Text('Apunta la cámara al código QR',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Step _buildStep1(Color primary) {
    final transferLabel = _mode == 'escanear'
        ? (_qrResult?.code ?? '-')
        : (_idController.text.trim().isEmpty ? '-' : _idController.text.trim());

    return Step(
      title: const Text('Validación'),
      isActive: _currentStep >= 1,
      state: _currentStep >= 1 ? StepState.editing : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border.all(color: Colors.grey.shade200),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.tag, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Text('ID: ',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                Expanded(
                  child: Text(transferLabel,
                      style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_validation == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_validation!.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('Sin resultados',
                    style: TextStyle(color: Colors.grey.shade500)),
              ),
            )
          else
            Column(
              children: () {
                // Agrupar por kit_id
                final kitGroups = <dynamic, List<Map<String, dynamic>>>{};
                for (final item in _validation!) {
                  final k = item['kit_id'];
                  if (k != null) {
                    kitGroups.putIfAbsent(k, () => []);
                    kitGroups[k]!.add(item);
                  }
                }
                final seenKits = <dynamic>{};
                final widgets = <Widget>[];
                for (final item in _validation!) {
                  final kitId = item['kit_id'];
                  if (kitId == null) {
                    widgets.add(_buildTransferCard(item, primary));
                  } else if (!seenKits.contains(kitId)) {
                    seenKits.add(kitId);
                    widgets.add(_buildKitGroup(kitGroups[kitId]!, primary));
                  }
                }
                return widgets;
              }(),
            ),
        ],
      ),
    );
  }
}

// ─── Transfer card helpers ────────────────────────────────────────────────────

extension _TransferCardHelpers on _SgaTransferArticleQrState {
  Widget _buildTransferCard(Map<String, dynamic> item, Color primary) {
    final article = item['article'];
    final transferId = item['id'];
    final warehouseToId = item['id_warehouse_to'];
    final desc =
        (article is Map) ? (article['short_desc']?.toString() ?? '') : '';
    final code = (article is Map)
        ? (article['sku_code']?.toString() ??
            article['code_sku']?.toString() ??
            '')
        : '';
    final qty = item['quantity']?.toString() ?? '0';
    final date = item['transfer_date']?.toString() ?? '';
    final qtyInt = int.tryParse(qty) ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
          Text(desc,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _InfoChip(label: 'Cantidad', value: qty),
              if (date.isNotEmpty) _InfoChip(label: 'Fecha', value: date),
              _InfoChip(label: 'Estado', value: 'En proceso'),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          _buildTransferActions(
            transferId: transferId,
            warehouseToId: warehouseToId,
            qty: qty,
            qtyInt: qtyInt,
            item: item,
          ),
        ],
      ),
    );
  }

  Widget _buildKitGroup(List<Map<String, dynamic>> kitItems, Color primary) {
    final first = kitItems.first;
    final kitId = first['kit_id'];
    final kit = first['kit'] as Map?;
    final kitName = kit?['name']?.toString() ?? 'Kit';
    final kitSku = kit?['sku_code']?.toString() ?? '';
    final kitQty = first['kit_quantity']?.toString() ?? '';
    final isMissingMode = _kitMissingMode.contains(kitId);
    final ctrlMap = _kitMissingControllers[kitId] ?? {};

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: isMissingMode
              ? Colors.orange.shade300
              : Colors.deepPurple.shade100,
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: isMissingMode
                  ? Colors.orange.withOpacity(0.06)
                  : Colors.deepPurple.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Cabecera del kit ─────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isMissingMode
                  ? Colors.orange.shade50
                  : Colors.deepPurple.shade50,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Row(
              children: [
                Icon(Icons.layers,
                    size: 18,
                    color: isMissingMode
                        ? Colors.orange.shade600
                        : Colors.deepPurple.shade400),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (kitSku.isNotEmpty)
                        Text(kitSku,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isMissingMode
                                  ? Colors.orange.shade400
                                  : Colors.deepPurple.shade300,
                              letterSpacing: 0.5,
                            )),
                      Text(kitName,
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isMissingMode
                                  ? Colors.orange.shade800
                                  : Colors.deepPurple.shade700)),
                    ],
                  ),
                ),
                if (kitQty.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isMissingMode
                          ? Colors.orange.shade400
                          : Colors.deepPurple.shade400,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$kitQty kit${int.tryParse(kitQty) == 1 ? '' : 's'}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),

          // ── Banner de modo faltantes ──────────────────────────
          if (isMissingMode)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                border:
                    Border(bottom: BorderSide(color: Colors.orange.shade100)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline,
                      size: 14, color: Colors.orange.shade700),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'El sistema reportará artículo por artículo desintegrando el kit. '
                      'Ajusta la cantidad real recibida de cada artículo.',
                      style: TextStyle(
                          fontSize: 11.5, color: Colors.orange.shade800),
                    ),
                  ),
                ],
              ),
            ),

          // ── Artículos constituyentes ──────────────────────────
          ...kitItems.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;
            final article = item['article'];
            final desc = (article is Map)
                ? (article['short_desc']?.toString() ?? '')
                : '';
            final code = (article is Map)
                ? (article['sku_code']?.toString() ??
                    article['code_sku']?.toString() ??
                    '')
                : '';
            final qty = item['quantity']?.toString() ?? '0';
            final ctrl = ctrlMap[item['id']];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (idx > 0) Divider(height: 1, color: Colors.grey.shade100),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 3,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isMissingMode
                              ? Colors.orange.shade200
                              : Colors.deepPurple.shade100,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (code.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 3),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(code,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey,
                                      letterSpacing: 0.5,
                                    )),
                              ),
                            if (desc.isNotEmpty)
                              Text(desc,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Cantidad: badge normal o campo editable
                      if (!isMissingMode)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.deepPurple.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(qty,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.deepPurple.shade600,
                              )),
                        )
                      else if (ctrl != null)
                        SizedBox(
                          width: 72,
                          child: TextField(
                            controller: ctrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.orange.shade800,
                            ),
                            onChanged: (v) {
                              final max = (item['quantity'] as num?)?.toInt() ?? 0;
                              final n = int.tryParse(v) ?? 0;
                              if (n > max) {
                                ctrl.text = max.toString();
                                ctrl.selection = TextSelection.collapsed(
                                    offset: ctrl.text.length);
                              }
                            },
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  vertical: 6, horizontal: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(6),
                                borderSide:
                                    BorderSide(color: Colors.orange.shade300),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(6),
                                borderSide:
                                    BorderSide(color: Colors.orange.shade300),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(6),
                                borderSide: BorderSide(
                                    color: Colors.orange.shade500, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          }),

          // ── Botones del kit ───────────────────────────────────
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: isMissingMode
                // Modo faltantes: Reportar + Volver
                ? Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _exitKitMissingMode(kitId),
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: const Text('Volver'),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () => _submitKitMissing(kitItems),
                          icon: const Icon(Icons.send_outlined, size: 16),
                          label: const Text('Reportar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade600,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                    ],
                  )
                // Modo normal: 3 botones
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _receiveKitTransfer(kitItems),
                        icon: const Icon(Icons.check_circle_outline, size: 16),
                        label: const Text('Recibido'),
                        style: ElevatedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _denyKitTransfer(kitItems),
                        icon: const Icon(Icons.cancel_outlined, size: 16),
                        label: const Text('Denegado'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _enterKitMissingMode(kitItems),
                        icon: const Icon(Icons.remove_circle_outline, size: 16),
                        label: const Text('Faltaron artículos'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.orange.shade700,
                          side: BorderSide(color: Colors.orange.shade300),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransferActions({
    required dynamic transferId,
    required dynamic warehouseToId,
    required String qty,
    required int qtyInt,
    required Map<String, dynamic> item,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          onPressed: () async {
            final slot = await _pickReceptionSlot(warehouseToId);
            if (slot == null || !mounted) return;
            await _updateGroupState(5, transferId.toString(),
                saved: qty, slotId: slot['id']);
          },
          icon: const Icon(Icons.check_circle_outline, size: 16),
          label: const Text('Recibido'),
          style: ElevatedButton.styleFrom(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _updateGroupState(2, transferId.toString()),
          icon: const Icon(Icons.cancel_outlined, size: 16),
          label: const Text('Denegado'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
            side: const BorderSide(color: Colors.red),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        if (qtyInt > 1)
          OutlinedButton.icon(
            onPressed: () => _promptMissing(transferId.toString(),
                maxQty: qtyInt - 1, item: item),
            icon: const Icon(Icons.remove_circle_outline, size: 16),
            label: const Text('Faltaron artículos'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.orange.shade700,
              side: BorderSide(color: Colors.orange.shade300),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
      ],
    );
  }

  // ── Stubs para acciones de kit ───────────────────────────────────────────────

  Future<void> _receiveKitTransfer(List<Map<String, dynamic>> kitItems) async {
    // TODO: implementar endpoint de recepción de kit completo
  }

  Future<void> _denyKitTransfer(List<Map<String, dynamic>> kitItems) async {
    // TODO: implementar endpoint de denegación de kit completo
  }

  // ── Modo "faltaron artículos" del kit ─────────────────────────────────────

  void _enterKitMissingMode(List<Map<String, dynamic>> kitItems) {
    final kitId = kitItems.first['kit_id'];
    final ctrlMap = <dynamic, TextEditingController>{};
    for (final item in kitItems) {
      ctrlMap[item['id']] = TextEditingController(
        text: item['quantity']?.toString() ?? '0',
      );
    }
    setState(() {
      _kitMissingControllers[kitId] = ctrlMap;
      _kitMissingMode.add(kitId);
    });
  }

  void _exitKitMissingMode(dynamic kitId) {
    final ctrlMap = _kitMissingControllers.remove(kitId);
    if (ctrlMap != null) {
      for (final c in ctrlMap.values) c.dispose();
    }
    setState(() => _kitMissingMode.remove(kitId));
  }

  Future<void> _submitKitMissing(List<Map<String, dynamic>> kitItems) async {
    final kitId = kitItems.first['kit_id'];
    final ctrlMap = _kitMissingControllers[kitId] ?? {};
    final entries = kitItems
        .map((item) => {
              'transfer_id': item['id'],
              'article': item['article'],
              'quantity':
                  double.tryParse(ctrlMap[item['id']]?.text ?? '0') ?? 0.0,
            })
        .toList();
    // TODO: llamar endpoint con quantities por artículo desintegrado
    _exitKitMissingMode(kitId);
  }
}

// ─── Reception Slot Picker ────────────────────────────────────────────────────

class _ReceptionSlotPickerSheet extends StatefulWidget {
  final dynamic warehouseId;
  const _ReceptionSlotPickerSheet({required this.warehouseId});

  @override
  State<_ReceptionSlotPickerSheet> createState() =>
      _ReceptionSlotPickerSheetState();
}

class _ReceptionSlotPickerSheetState extends State<_ReceptionSlotPickerSheet> {
  List<dynamic> _slots = [];
  List<dynamic> _filtered = [];
  bool _loading = false;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/location/slots/dependency/reception?warehouse_id=${widget.warehouseId}',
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
  }

  @override
  Widget build(BuildContext context) {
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
            const Text('Seleccionar ubicación de recepción',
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
                    maxHeight: MediaQuery.of(context).size.height * 0.45),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _filtered.length,
                  itemBuilder: (ctx, i) {
                    final slot = _filtered[i] as Map;
                    final code = slot['code']?.toString() ?? '';
                    final denominacion = slot['denominacion']?.toString() ?? '';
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
                            if (denominacion.isNotEmpty)
                              Text(denominacion,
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

class _ModeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color primary;

  const _ModeCard({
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
                  Text(title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? primary.withOpacity(0.9)
                            : Colors.grey.shade900,
                      ),
                      overflow: TextOverflow.ellipsis),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 10.5, color: Colors.grey.shade500),
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogQtyBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final Color primary;

  const _DialogQtyBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: enabled ? primary.withOpacity(0.08) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: enabled ? primary.withOpacity(0.3) : Colors.grey.shade200,
          ),
        ),
        child: Icon(icon,
            size: 20, color: enabled ? primary : Colors.grey.shade300),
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
