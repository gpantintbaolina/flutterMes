import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';
import 'package:flutter_application_1/pages/sga_location_success.dart';

class SgaTransferArticleQr extends StatefulWidget {
  const SgaTransferArticleQr({super.key});

  @override
  State<SgaTransferArticleQr> createState() => _SgaTransferArticleQrState();
}

class _SgaTransferArticleQrState extends State<SgaTransferArticleQr> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  int _currentStep = 0;
  bool _loading = false;
  // Bloquea acciones de transferencia mientras una está en curso (evita doble click)
  bool _busy = false;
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

  // ── Lotes de kit (filas nuevas, id_article nulo): modo parcial por fila ──
  final Set<dynamic> _kitLotMissingMode = {};
  final Map<dynamic, TextEditingController> _kitLotSavedCtrl = {};
  final Map<dynamic, Map<String, TextEditingController>> _kitLotMissingCtrls =
      {};

  // ── Recepción múltiple (TOBALINA-1043): filas de artículo marcadas para
  // recibirlas completas en una misma ubicación ──
  final Set<dynamic> _bulkSelected = {};

  // Almacenes del usuario ("Usuarios por almacén"). Solo quien es usuario del
  // almacén DESTINO puede validar la entrada. null = aún cargando.
  Set<int>? _myWarehouseIds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchMyWarehouses());
  }

  Future<void> _fetchMyWarehouses() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
        loader: false,
      );
      final data = (res is Map && res['data'] is List)
          ? res['data'] as List
          : (res is List ? res : const []);
      final ids = data
          .whereType<Map>()
          .map((w) => int.tryParse(w['id']?.toString() ?? ''))
          .whereType<int>()
          .toSet();
      if (mounted) setState(() => _myWarehouseIds = ids);
    } catch (_) {
      // Sin la lista no se habilita la validación (el backend también lo exige).
      if (mounted) setState(() => _myWarehouseIds = <int>{});
    }
  }

  /// ¿Puede el usuario validar la entrada en este almacén destino?
  bool _canValidate(dynamic warehouseToId) {
    final id = int.tryParse(warehouseToId?.toString() ?? '');
    return id != null && (_myWarehouseIds?.contains(id) ?? false);
  }

  Widget _validationBlockedNotice() {
    if (_myWarehouseIds == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: LinearProgressIndicator(),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        border: Border.all(color: Colors.red.shade200),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, size: 18, color: Colors.red.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'No eres usuario del almacén de destino. Pide que te den de alta '
              'como usuario de ese almacén para validar la entrada.',
              style: TextStyle(fontSize: 12.5, color: Colors.red.shade800),
            ),
          ),
        ],
      ),
    );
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
    for (final c in _kitLotSavedCtrl.values) {
      c.dispose();
    }
    for (final ctrlMap in _kitLotMissingCtrls.values) {
      for (final c in ctrlMap.values) {
        c.dispose();
      }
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
        _bulkSelected.clear();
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

  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Map?> _pickReceptionSlot(dynamic warehouseId,
      {String costCenter = ''}) {
    final fetchingSlots =
        StringBuffer('api/v1/sga/location/slots/list?warehouse_id=$warehouseId'
            '&exclude_dependency_keys=reception,quarantine,crossdocking');
    fetchingSlots.write('&cost_center=${Uri.encodeQueryComponent(costCenter)}');
    return showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: warehouseId,
        fetchingSlots: fetchingSlots.toString(),
      ),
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

    final costCenter = item['cost_center']?.toString().trim() ?? '';
    final slot = await _pickReceptionSlot(item['id_warehouse_to'],
        costCenter: costCenter);
    if (slot == null || !mounted) return;

    await _updateGroupState(6, transferId,
        saved: savedText!, slotId: slot['id'], item: item, slot: slot);
  }

  Future<void> _updateGroupState(int state, String transferId,
      {String saved = '0',
      dynamic slotId,
      Map<String, dynamic>? item,
      Map? slot}) async {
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
      // Se apaga el loader antes de apilar la pantalla de resultado.
      setState(() => _loading = false);
      await _showResult(state, transferId,
          item: item, slot: slot, saved: saved);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo actualizar: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Pantalla de resultado tras recibir, recibir en parte o denegar una
  /// entrada (la misma que usa cross docking). "Seguir" recarga la
  /// transferencia para validar el resto; si ya no queda nada pendiente,
  /// vuelve al paso de identificar otra.
  Future<void> _showResult(int state, String transferId,
      {Map<String, dynamic>? item,
      Map? slot,
      String saved = '0',
      String? label,
      String? labelKey,
      String? sentLabel,
      String? savedLabel}) async {
    final article = item?['article'];
    final desc =
        (article is Map) ? (article['short_desc']?.toString() ?? '') : '';
    final code = (article is Map)
        ? (article['sku_code']?.toString() ??
            article['code_sku']?.toString() ??
            '')
        : '';
    final sent = sentLabel ?? item?['quantity']?.toString() ?? '';
    final slotLabel = slot == null
        ? ''
        : (slot['code'] ?? slot['denominacion'] ?? slot['id'])?.toString() ??
            '';

    final String title;
    final String message;
    switch (state) {
      case 5:
        title = 'Entrada recibida';
        message = 'Las unidades se han dado de alta en la ubicación elegida.';
        break;
      case 6:
        title = 'Recepción parcial registrada';
        message = 'Se ha recibido parte de lo enviado; lo que faltó queda '
            'registrado en el traslado.';
        break;
      case 2:
        title = 'Entrada denegada';
        message = 'El traslado queda denegado y no entra en este almacén.';
        break;
      default:
        title = 'Traslado actualizado';
        message = 'El estado del traslado se ha guardado.';
    }

    final action = await SgaLocationSuccessPage.show(
      context,
      title: title,
      message: message,
      details: [
        MapEntry(labelKey ?? (label != null ? 'Kit' : 'Artículo'),
            label ?? [code, desc].where((e) => e.isNotEmpty).join(' · ')),
        MapEntry('Enviado', sent),
        if ((state == 5 || state == 6) && (savedLabel ?? saved).isNotEmpty)
          MapEntry('Recibido', savedLabel ?? saved),
        if (slotLabel.isNotEmpty) MapEntry('Ubicación', slotLabel),
        MapEntry('Traslado', '#$transferId'),
      ],
      newOperationLabel: 'Seguir con la transferencia',
    );
    if (!mounted) return;
    if (action != SgaLocationSuccessAction.newOperation) {
      Navigator.of(context).pop();
      return;
    }
    await _validateAndNext();
    if (mounted && (_validation?.isEmpty ?? true)) {
      setState(() {
        _currentStep = 0;
        _validation = null;
        _idController.clear();
        _qrResult = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      goBack: true,
      codeTitle: 'Recepción de transferencias de artículos',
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
                // Filas antiguas de kit (una por componente, con
                // id_article): se agrupan por kit_id. Las filas nuevas por
                // lote de kit (id_article nulo) van cada una en su tarjeta.
                final kitGroups = <dynamic, List<Map<String, dynamic>>>{};
                for (final item in _validation!) {
                  final k = item['kit_id'];
                  if (k != null && !_isKitLotRow(item)) {
                    kitGroups.putIfAbsent(k, () => []);
                    kitGroups[k]!.add(item);
                  }
                }
                final seenKits = <dynamic>{};
                final widgets = <Widget>[];
                final bulkBar = _buildBulkBar(primary);
                if (bulkBar != null) widgets.add(bulkBar);
                for (final item in _validation!) {
                  final kitId = item['kit_id'];
                  if (kitId == null) {
                    widgets.add(_buildTransferCard(item, primary));
                  } else if (_isKitLotRow(item)) {
                    widgets.add(_buildKitLotCard(item, primary));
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

  // ── Acciones de kit ──────────────────────────────────────────────────────────

  /// Fila de traslado por lote de kit (TOBALINA-1037): `kit_id` informado y
  /// `id_article` nulo. Las filas antiguas (una por componente, con
  /// `id_article`) solo cambian de estado.
  bool _isKitLotRow(Map item) =>
      item['kit_id'] != null && item['id_article'] == null;

  /// POST de estado de una fila del traslado. Devuelve `true` si fue bien.
  Future<bool> _postTransferStatus(
      dynamic transferId, Map<String, dynamic> body) async {
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/group/$transferId',
        jsonData: FormData.fromMap(body),
        loader: false,
      );
      return true;
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
      return false;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar: $e')),
        );
      }
      return false;
    }
  }

  String _kitLabelOf(Map item) {
    final kit = item['kit'] as Map?;
    return [kit?['sku_code']?.toString() ?? '', kit?['name']?.toString() ?? '']
        .where((e) => e.isNotEmpty)
        .join(' · ');
  }

  /// Recepción completa de un grupo de filas antiguas del kit (solo estado)
  /// o de un lote de kit (pide el hueco destino y mueve el lote).
  Future<void> _receiveKitTransfer(List<Map<String, dynamic>> kitItems) async {
    if (kitItems.isEmpty) return;
    await _runAction(() async {
      final lots = kitItems.where(_isKitLotRow).toList();
      final legacy = kitItems.where((i) => !_isKitLotRow(i)).toList();

      Map? slot;
      if (lots.isNotEmpty) {
        final first = lots.first;
        slot = await _pickReceptionSlot(first['id_warehouse_to'],
            costCenter: first['kit_cost_center']?.toString().trim() ?? '');
        if (slot == null || !mounted) return;
      }

      setState(() => _loading = true);
      var ok = true;
      for (final item in lots) {
        ok = await _postTransferStatus(
                item['id'], {'status_id': 5, 'slot_id': slot!['id']}) &&
            ok;
        if (!mounted) return;
      }
      for (final item in legacy) {
        ok = await _postTransferStatus(item['id'], {'status_id': 5}) && ok;
        if (!mounted) return;
      }
      setState(() => _loading = false);
      if (!ok) return;

      final first = kitItems.first;
      await _showResult(5, first['id'].toString(),
          item: first,
          slot: slot,
          label: _kitLabelOf(first),
          sentLabel: _kitSentLabel(first),
          savedLabel: _kitSentLabel(first));
    });
  }

  /// Denegación: no llegó nada. En lotes de kit el backend da de baja el lote
  /// en tránsito con incidencia; en filas antiguas solo cambia el estado.
  Future<void> _denyKitTransfer(List<Map<String, dynamic>> kitItems) async {
    if (kitItems.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Denegar kit'),
        content: Text(
            '¿Confirmas que no ha llegado nada de "${_kitLabelOf(kitItems.first)}"? '
            'Se registrará una incidencia.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Denegar')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _runAction(() async {
      setState(() => _loading = true);
      var ok = true;
      for (final item in kitItems) {
        ok = await _postTransferStatus(item['id'], {'status_id': 2}) && ok;
        if (!mounted) return;
      }
      setState(() => _loading = false);
      if (!ok) return;
      final first = kitItems.first;
      await _showResult(2, first['id'].toString(),
          item: first,
          label: _kitLabelOf(first),
          sentLabel: _kitSentLabel(first));
    });
  }

  String _kitSentLabel(Map item) {
    if (_isKitLotRow(item)) {
      final q = item['kit_quantity'] ?? item['quantity'];
      return '${_fmtNum(q)} kit(s)';
    }
    return item['kit_quantity'] != null
        ? '${_fmtNum(item['kit_quantity'])} kit(s)'
        : (item['quantity']?.toString() ?? '');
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
      for (final c in ctrlMap.values) {
        c.dispose();
      }
    }
    setState(() => _kitMissingMode.remove(kitId));
  }

  /// Repinta desde las extensiones (setState es protegido).
  void _refresh() => setState(() {});

  /// setState accesible desde la extensión de las tarjetas (TOBALINA-1043).
  void _update(VoidCallback fn) => setState(fn);

  /// Motivo por el que el reporte parcial no tiene sentido (null si lo tiene):
  /// si no llegó nada se usa "Denegado" y si llegó todo, "Recibido".
  String? _partialBlockReason({required bool nothing, required bool all}) {
    if (nothing) return 'No ha llegado nada: usa "Denegado".';
    if (all) return 'Ha llegado todo: usa "Recibido".';
    return null;
  }

  /// Cantidad tecleada (admite coma decimal); null si está vacía o no es número.
  double? _parseQty(String? text) {
    final s = (text ?? '').trim().replaceAll(',', '.');
    return s.isEmpty ? null : double.tryParse(s);
  }

  double _kitLotQty(Map item) =>
      (item['kit_quantity'] as num?)?.toDouble() ??
      (item['quantity'] as num?)?.toDouble() ??
      0.0;

  /// Piezas de un componente que viajaban en `saved` kits del lote.
  double _kitLotMaxReceived(Map item, Map comp, double saved) {
    final sentQty = (comp['qty'] as num?)?.toDouble() ?? 0.0;
    final kitQty = _kitLotQty(item);
    if (kitQty <= 0) return sentQty;
    return sentQty * saved.clamp(0, kitQty) / kitQty;
  }

  /// Filas antiguas del kit: estado del formulario de cantidades recibidas.
  String? _kitMissingBlockReason(List<Map<String, dynamic>> kitItems) {
    final ctrlMap = _kitMissingControllers[kitItems.first['kit_id']] ?? {};
    var nothing = true;
    var all = true;
    for (final item in kitItems) {
      final sent = (item['quantity'] as num?)?.toDouble() ??
          double.tryParse('${item['quantity']}') ??
          0.0;
      final got = _parseQty(ctrlMap[item['id']]?.text);
      if (got == null) return 'Completa las cantidades recibidas.';
      if (got > 0) nothing = false;
      if (got < sent) all = false;
    }
    return _partialBlockReason(nothing: nothing, all: all);
  }

  /// Lote de kit: estado del formulario (kits recibidos + piezas recibidas).
  String? _kitLotBlockReason(Map<String, dynamic> item) {
    final id = item['id'];
    final saved = _parseQty(_kitLotSavedCtrl[id]?.text);
    if (saved == null) return 'Indica los kits recibidos.';
    final ctrls = _kitLotMissingCtrls[id] ?? {};
    var nothing = saved <= 0;
    var anyPiece = false;
    var allPieces = true;
    for (final comp in _kitLotComponents(item)) {
      final got = _parseQty(ctrls['${comp['article_id']}']?.text);
      if (got == null) return 'Completa las piezas recibidas.';
      if (got > 0) anyPiece = true;
      if (got < _kitLotMaxReceived(item, comp, saved) - 1e-9) {
        allPieces = false;
      }
    }
    if (!anyPiece) nothing = true;
    return _partialBlockReason(
        nothing: nothing, all: saved >= _kitLotQty(item) && allPieces);
  }

  Widget _partialBlockNotice(String reason) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 14, color: Colors.grey.shade600),
            const SizedBox(width: 6),
            Expanded(
              child: Text(reason,
                  style:
                      TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
            ),
          ],
        ),
      );

  /// Filas antiguas del kit (una por componente): solo cambia el estado de
  /// cada fila según lo recibido (todo → 5, nada → 2, parte → 6).
  Future<void> _submitKitMissing(List<Map<String, dynamic>> kitItems) async {
    final kitId = kitItems.first['kit_id'];
    final ctrlMap = _kitMissingControllers[kitId] ?? {};
    double sentOf(Map item) =>
        (item['quantity'] as num?)?.toDouble() ??
        double.tryParse('${item['quantity']}') ??
        0.0;
    // No se puede recibir más de lo enviado (ni cantidades negativas).
    for (final item in kitItems) {
      final sent = sentOf(item);
      final got = _parseQty(ctrlMap[item['id']]?.text);
      if (got == null || got < 0 || got > sent) {
        final art = (item['article'] as Map?) ?? {};
        final name = art['sku_code']?.toString() ??
            art['code_sku']?.toString() ??
            art['short_desc']?.toString() ??
            'Artículo #${item['id_article']}';
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            '$name: la cantidad recibida debe estar entre 0 y ${_fmtNum(sent)}'));
        return;
      }
    }
    await _runAction(() async {
      setState(() => _loading = true);
      var ok = true;
      for (final item in kitItems) {
        final sent = sentOf(item);
        final got = _parseQty(ctrlMap[item['id']]?.text) ?? sent;
        final status = got >= sent ? 5 : (got <= 0 ? 2 : 6);
        ok = await _postTransferStatus(item['id'], {
              'status_id': status,
              if (status == 6) 'saved': got,
            }) &&
            ok;
        if (!mounted) return;
      }
      setState(() => _loading = false);
      if (!ok) return;
      _exitKitMissingMode(kitId);
      final first = kitItems.first;
      await _showResult(6, first['id'].toString(),
          item: first,
          label: _kitLabelOf(first),
          sentLabel: _kitSentLabel(first));
    });
  }

  // ── Lote de kit (fila nueva) ───────────────────────────────────────────────

  /// Contenido que viaja: `kit_components` {article_id: cantidad}; si no
  /// viene, la receta × kits enviados. Cada entrada: {article_id, label, qty}.
  List<Map<String, dynamic>> _kitLotComponents(Map item) {
    final kit = (item['kit'] as Map?) ?? {};
    final recipe = ((kit['items'] as List?) ?? const []).whereType<Map>();
    final labels = <String, String>{};
    for (final it in recipe) {
      final art = (it['article'] as Map?) ?? {};
      labels['${it['article_id']}'] = [
        art['sku_code']?.toString() ?? '',
        art['short_desc']?.toString() ?? '',
      ].where((e) => e.isNotEmpty).join(' — ');
    }
    final out = <Map<String, dynamic>>[];
    final comps = item['kit_components'];
    if (comps is Map && comps.isNotEmpty) {
      comps.forEach((k, v) {
        out.add({
          'article_id': int.tryParse('$k') ?? k,
          'label': labels['$k'] ?? 'Artículo #$k',
          'qty': (v is num) ? v.toDouble() : (double.tryParse('$v') ?? 0.0),
        });
      });
    } else if (comps is List && comps.isNotEmpty) {
      // Defensa: array PHP con claves 0..n (no debería pasar con ids reales).
      for (final c in comps.whereType<Map>()) {
        final id = c['article_id'];
        out.add({
          'article_id': id,
          'label': labels['$id'] ?? 'Artículo #$id',
          'qty': (c['quantity'] as num?)?.toDouble() ?? 0.0,
        });
      }
    } else {
      final kq = (item['kit_quantity'] as num?)?.toDouble() ??
          (item['quantity'] as num?)?.toDouble() ??
          0.0;
      for (final it in recipe) {
        out.add({
          'article_id': it['article_id'],
          'label': labels['${it['article_id']}'] ?? '',
          'qty': ((it['quantity'] as num?)?.toDouble() ?? 0.0) * kq,
        });
      }
    }
    return out;
  }

  void _enterKitLotMissingMode(Map<String, dynamic> item) {
    final id = item['id'];
    final kq = (item['kit_quantity'] as num?) ?? (item['quantity'] as num?);
    _kitLotSavedCtrl[id]?.dispose();
    _kitLotSavedCtrl[id] = TextEditingController(text: _fmtNum(kq));
    final old = _kitLotMissingCtrls.remove(id);
    if (old != null) {
      for (final c in old.values) {
        c.dispose();
      }
    }
    // Piezas recibidas por componente: por defecto, todo lo enviado.
    _kitLotMissingCtrls[id] = {
      for (final c in _kitLotComponents(item))
        '${c['article_id']}': TextEditingController(text: _fmtNum(c['qty'])),
    };
    setState(() => _kitLotMissingMode.add(id));
  }

  void _exitKitLotMissingMode(dynamic id) {
    _kitLotSavedCtrl.remove(id)?.dispose();
    final m = _kitLotMissingCtrls.remove(id);
    if (m != null) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    setState(() => _kitLotMissingMode.remove(id));
  }

  /// Recepción parcial de un lote: `saved` = kits recibidos y
  /// `missing_components` = piezas que faltan en los kits recibidos
  /// (lo que viajaba en ellos menos las piezas recibidas que indica el usuario).
  Future<void> _submitKitLotPartial(Map<String, dynamic> item) async {
    final id = item['id'];
    final kitQty = _kitLotQty(item);
    final saved = _parseQty(_kitLotSavedCtrl[id]?.text);
    if (saved == null || saved < 0 || saved > kitQty) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          'Indica los kits recibidos (entre 0 y ${_fmtNum(kitQty)})'));
      return;
    }
    if (saved == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se ha recibido ningún kit: usa "Denegado"'));
      return;
    }
    // Las piezas recibidas no pueden superar las que viajaban en los kits
    // recibidos; la diferencia es lo que falta.
    final ctrls = _kitLotMissingCtrls[id] ?? {};
    final missing = <Map<String, dynamic>>[];
    for (final comp in _kitLotComponents(item)) {
      final articleId = '${comp['article_id']}';
      final max = _kitLotMaxReceived(item, comp, saved);
      final got = _parseQty(ctrls[articleId]?.text);
      if (got == null || got < 0 || got > max + 1e-9) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            '${comp['label'] ?? 'Artículo #$articleId'}: las piezas '
            'recibidas deben estar entre 0 y ${_fmtNum(max)}'));
        return;
      }
      final lack = max - got;
      if (lack > 1e-9) {
        missing.add({
          'article_id': int.tryParse(articleId) ?? articleId,
          'quantity': lack
        });
      }
    }
    final allReceived = saved >= kitQty && missing.isEmpty;

    await _runAction(() async {
      final slot = await _pickReceptionSlot(item['id_warehouse_to'],
          costCenter: item['kit_cost_center']?.toString().trim() ?? '');
      if (slot == null || !mounted) return;
      setState(() => _loading = true);
      final ok = await _postTransferStatus(id, {
        'status_id': allReceived ? 5 : 6,
        'slot_id': slot['id'],
        if (!allReceived) 'saved': saved,
        if (!allReceived && missing.isNotEmpty) 'missing_components': missing,
      });
      if (!mounted) return;
      setState(() => _loading = false);
      if (!ok) return;
      _exitKitLotMissingMode(id);
      await _showResult(allReceived ? 5 : 6, id.toString(),
          item: item,
          slot: slot,
          label: _kitLabelOf(item),
          sentLabel: _kitSentLabel(item),
          savedLabel: '${_fmtNum(saved)} kit(s)'
              '${missing.isNotEmpty ? ' (faltan ${missing.length} pieza(s))' : ''}');
    });
  }

  Widget _buildKitLotCard(Map<String, dynamic> item, Color primary) {
    final id = item['id'];
    final kit = item['kit'] as Map?;
    final kitName = kit?['name']?.toString() ?? 'Kit';
    final kitSku = kit?['sku_code']?.toString() ?? '';
    final kitQty = _fmtNum(item['kit_quantity'] ?? item['quantity']);
    final kitQtyNum = (item['kit_quantity'] as num?)?.toDouble() ??
        (item['quantity'] as num?)?.toDouble() ??
        0.0;
    // Recorta el valor del campo al máximo permitido mientras se escribe.
    void clampCtrl(TextEditingController? c, double max) {
      if (c == null) return;
      final n = _parseQty(c.text);
      if (n != null && n > max + 1e-9) {
        c.text = _fmtNum(max);
        c.selection = TextSelection.collapsed(offset: c.text.length);
      }
    }

    // Piezas que viajaban en los kits recibidos (máximo recibible).
    double maxReceivedOf(Map c) => _kitLotMaxReceived(
        item, c, _parseQty(_kitLotSavedCtrl[id]?.text) ?? kitQtyNum);

    final incomplete = item['kit_incomplete'] == true;
    final isMissingMode = _kitLotMissingMode.contains(id);
    final comps = _kitLotComponents(item);
    final missingCtrls = _kitLotMissingCtrls[id] ?? {};
    final accent = isMissingMode ? Colors.orange : Colors.deepPurple;
    final lotBlockReason = isMissingMode ? _kitLotBlockReason(item) : null;
    final bulkSelectable =
        !isMissingMode && _canValidate(item['id_warehouse_to']);
    final bulkSelected = _bulkSelected.contains(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: accent.shade200, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Cabecera ──────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: accent.shade50,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Row(
              children: [
                Icon(Icons.layers, size: 18, color: accent.shade400),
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
                              color: accent.shade300,
                              letterSpacing: 0.5,
                            )),
                      Text(kitName,
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: accent.shade700)),
                    ],
                  ),
                ),
                if (incomplete) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('Incompleto',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.orange.shade900)),
                  ),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.shade400,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('$kitQty kit${kitQty == '1' ? '' : 's'}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
                if (bulkSelectable) ...[
                  const SizedBox(width: 6),
                  SizedBox(
                    height: 24,
                    width: 24,
                    child: Checkbox(
                      value: bulkSelected,
                      visualDensity: VisualDensity.compact,
                      onChanged: _busy
                          ? null
                          : (v) => _update(() {
                                if (v == true) {
                                  _bulkSelected.add(id);
                                } else {
                                  _bulkSelected.remove(id);
                                }
                              }),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (isMissingMode) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: Colors.orange.shade50,
              child: Text(
                'Indica cuántos kits han llegado y cuántas piezas de cada '
                'artículo han llegado en ellos. Los kits no recibidos y las '
                'piezas que faltan quedan como incidencia.',
                style: TextStyle(fontSize: 11.5, color: Colors.orange.shade800),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Kits recibidos',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  SizedBox(
                    width: 80,
                    child: TextField(
                      controller: _kitLotSavedCtrl[id],
                      keyboardType: TextInputType.number,
                      onChanged: (_) {
                        clampCtrl(_kitLotSavedCtrl[id], kitQtyNum);
                        // Al cambiar los kits recibidos, las piezas recibidas
                        // pasan a ser el contenido completo de esos kits.
                        if (_parseQty(_kitLotSavedCtrl[id]?.text) != null) {
                          for (final c in comps) {
                            missingCtrls['${c['article_id']}']?.text =
                                _fmtNum(maxReceivedOf(c));
                          }
                        }
                        setState(() {});
                      },
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        isDense: true,
                        helperText: 'de $kitQty',
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 6, horizontal: 8),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // ── Contenido que viaja ───────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
            child: Text(
                isMissingMode ? 'Piezas recibidas' : 'Contenido enviado',
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600)),
          ),
          ...comps.map((c) {
            final ctrl = missingCtrls['${c['article_id']}'];
            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(c['label']?.toString() ?? '',
                        style: const TextStyle(fontSize: 12.5)),
                  ),
                  const SizedBox(width: 8),
                  if (!isMissingMode || ctrl == null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(_fmtNum(c['qty']),
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.deepPurple.shade600)),
                    )
                  else
                    SizedBox(
                      width: 80,
                      child: TextField(
                        controller: ctrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        textAlign: TextAlign.center,
                        onChanged: (_) {
                          clampCtrl(ctrl, maxReceivedOf(c));
                          setState(() {});
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          helperText: 'de ${_fmtNum(maxReceivedOf(c))}',
                          contentPadding: const EdgeInsets.symmetric(
                              vertical: 6, horizontal: 8),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          const Divider(height: 1),
          if (lotBlockReason != null) _partialBlockNotice(lotBlockReason),
          Padding(
            padding: const EdgeInsets.all(12),
            child: isMissingMode
                ? Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _busy ? null : () => _exitKitLotMissingMode(id),
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: const Text('', style: TextStyle(fontSize: 10)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _busy || lotBlockReason != null
                              ? null
                              : () => _submitKitLotPartial(item),
                          icon: const Icon(Icons.send_outlined, size: 16),
                          label: const Text('Reportar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade600,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  )
                : !_canValidate(item['id_warehouse_to'])
                    ? _validationBlockedNotice()
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _receiveKitTransfer([item]),
                            icon: const Icon(Icons.check_circle_outline,
                                size: 16),
                            label: const Text('Recibido'),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                _busy ? null : () => _denyKitTransfer([item]),
                            icon: const Icon(Icons.cancel_outlined, size: 16),
                            label: const Text('Denegado'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _enterKitLotMissingMode(item),
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 16),
                            label: const Text('Faltaron kits o piezas'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.orange.shade700,
                              side: BorderSide(color: Colors.orange.shade300),
                            ),
                          ),
                        ],
                      ),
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
    final selectable = _canValidate(warehouseToId);
    final selected = _bulkSelected.contains(transferId);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: selected ? primary.withValues(alpha: 0.04) : Colors.white,
        border: Border.all(
            color: selected ? primary : Colors.grey.shade200,
            width: selected ? 1.5 : 1),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: code.isNotEmpty
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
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
                      )
                    : const SizedBox.shrink(),
              ),
              if (selectable)
                SizedBox(
                  height: 24,
                  width: 24,
                  child: Checkbox(
                    value: selected,
                    visualDensity: VisualDensity.compact,
                    onChanged: _busy
                        ? null
                        : (v) => _update(() {
                              if (v == true) {
                                _bulkSelected.add(transferId);
                              } else {
                                _bulkSelected.remove(transferId);
                              }
                            }),
                  ),
                ),
            ],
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
    final legacyBlockReason =
        isMissingMode ? _kitMissingBlockReason(kitItems) : null;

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
                              final max =
                                  (item['quantity'] as num?)?.toInt() ?? 0;
                              final n = int.tryParse(v) ?? 0;
                              if (n > max) {
                                ctrl.text = max.toString();
                                ctrl.selection = TextSelection.collapsed(
                                    offset: ctrl.text.length);
                              }
                              _refresh();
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
          if (legacyBlockReason != null) _partialBlockNotice(legacyBlockReason),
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
                          onPressed: _busy || legacyBlockReason != null
                              ? null
                              : () => _submitKitMissing(kitItems),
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
                // Sin permiso en el almacén destino: solo el aviso.
                : !_canValidate(first['id_warehouse_to'])
                    ? _validationBlockedNotice()
                    // Modo normal: 3 botones
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _receiveKitTransfer(kitItems),
                            icon: const Icon(Icons.check_circle_outline,
                                size: 16),
                            label: const Text('Recibido'),
                            style: ElevatedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                _busy ? null : () => _denyKitTransfer(kitItems),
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
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 16),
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

  // ── Recepción múltiple (TOBALINA-1043) ──────────────────────────────────────

  /// Filas que el usuario puede validar y que se ubican en un hueco: artículos
  /// y lotes de kit (los que no están en modo "faltan piezas"). Las filas
  /// antiguas de kit (una por componente) solo cambian de estado y no entran.
  List<Map<String, dynamic>> get _bulkCandidates => (_validation ?? const [])
      .where((i) =>
          (i['kit_id'] == null ||
              (_isKitLotRow(i) && !_kitLotMissingMode.contains(i['id']))) &&
          _canValidate(i['id_warehouse_to']))
      .toList();

  /// Centro de coste con el que entra la fila (el lote de kit lleva el suyo).
  String _bulkCostCenter(Map i) =>
      (_isKitLotRow(i) ? i['kit_cost_center'] : i['cost_center'])
          ?.toString()
          .trim() ??
      '';

  List<Map<String, dynamic>> get _bulkSelectedItems =>
      _bulkCandidates.where((i) => _bulkSelected.contains(i['id'])).toList();

  /// Motivo por el que la selección no puede ir a una sola ubicación, o null.
  /// Todas deben entrar en el mismo almacén destino y con el mismo centro de
  /// coste: la ubicación elegida tiene que valer para todas.
  String? _bulkBlockReason(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return null;
    final warehouses =
        items.map((i) => i['id_warehouse_to']?.toString() ?? '').toSet();
    if (warehouses.length > 1) {
      return 'Los artículos seleccionados van a almacenes distintos.';
    }
    final costCenters =
        items.map(_bulkCostCenter).toSet();
    if (costCenters.length > 1) {
      return 'Los artículos seleccionados tienen centros de coste distintos.';
    }
    return null;
  }

  Widget? _buildBulkBar(Color primary) {
    final candidates = _bulkCandidates;
    if (candidates.length < 2) return null;
    final selected = _bulkSelectedItems;
    final blockReason = _bulkBlockReason(selected);
    final allSelected = selected.length == candidates.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.05),
        border: Border.all(color: primary.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checklist, size: 18, color: primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  selected.isEmpty
                      ? 'Marca varios artículos o kits para recibirlos completos en una misma ubicación'
                      : '${selected.length} de ${candidates.length} seleccionados',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _update(() {
                          if (allSelected) {
                            _bulkSelected.clear();
                          } else {
                            _bulkSelected
                                .addAll(candidates.map((i) => i['id']));
                          }
                        }),
                child: Text(allSelected ? 'Quitar todos' : 'Todos'),
              ),
            ],
          ),
          if (blockReason != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(blockReason,
                  style:
                      TextStyle(fontSize: 12, color: Colors.orange.shade800)),
            ),
          if (selected.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _busy || blockReason != null
                    ? null
                    : () => _runAction(() => _receiveSelected(selected)),
                icon: const Icon(Icons.move_to_inbox_outlined, size: 18),
                label: Text(
                    'Recibir ${selected.length} completos en una ubicación'),
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Recibe completas (estado 5, todo lo enviado) las filas marcadas en una
  /// única ubicación. Las recepciones parciales siguen siendo una a una.
  Future<void> _receiveSelected(List<Map<String, dynamic>> items) async {
    if (items.isEmpty || _bulkBlockReason(items) != null) return;
    final first = items.first;
    final slot = await _pickReceptionSlot(first['id_warehouse_to'],
        costCenter: _bulkCostCenter(first));
    if (slot == null || !mounted) return;

    _update(() => _loading = true);
    final failed = <Map<String, dynamic>>[];
    num totalQty = 0;
    num totalKits = 0;
    for (final item in items) {
      final isKit = _isKitLotRow(item);
      final qty = item['quantity']?.toString() ?? '0';
      // Lote de kit: recepción completa como en _receiveKitTransfer (sin
      // 'saved'); artículo: todo lo enviado.
      final ok = await _postTransferStatus(
          item['id'],
          isKit
              ? {'status_id': 5, 'slot_id': slot['id']}
              : {'status_id': 5, 'saved': qty, 'slot_id': slot['id']});
      if (!mounted) return;
      if (!ok) {
        failed.add(item);
      } else if (isKit) {
        totalKits += _kitLotQty(item);
      } else {
        totalQty += num.tryParse(qty) ?? 0;
      }
    }
    _update(() => _loading = false);

    final okCount = items.length - failed.length;
    // Si fallaron todos, los errores ya se mostraron en _postTransferStatus.
    if (okCount == 0) return;
    if (failed.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${failed.length} fila(s) no se pudieron recibir; '
            'revísalos uno a uno.'),
      ));
    }
    await _showResult(5, items.map((i) => i['id']).join(', #'),
        slot: slot,
        labelKey: 'Artículos / kits',
        label: '$okCount de ${items.length} recibidos',
        sentLabel: _bulkTotalLabel(totalQty, totalKits),
        savedLabel: _bulkTotalLabel(totalQty, totalKits));
  }

  String _bulkTotalLabel(num units, num kits) {
    final parts = <String>[
      if (units > 0) '${_fmtNum(units)} ud.',
      if (kits > 0) '${_fmtNum(kits)} kit${kits == 1 ? '' : 's'}',
    ];
    return parts.isEmpty ? '0' : parts.join(' + ');
  }

  Widget _buildTransferActions({
    required dynamic transferId,
    required dynamic warehouseToId,
    required String qty,
    required int qtyInt,
    required Map<String, dynamic> item,
  }) {
    if (!_canValidate(warehouseToId)) return _validationBlockedNotice();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          onPressed: _busy
              ? null
              : () => _runAction(() async {
                    final costCenter =
                        item['cost_center']?.toString().trim() ?? '';
                    final slot = await _pickReceptionSlot(warehouseToId,
                        costCenter: costCenter);
                    if (slot == null || !mounted) return;
                    await _updateGroupState(5, transferId.toString(),
                        saved: qty, slotId: slot['id'], item: item, slot: slot);
                  }),
          icon: const Icon(Icons.check_circle_outline, size: 16),
          label: const Text('Recibido'),
          style: ElevatedButton.styleFrom(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _runAction(() =>
                  _updateGroupState(2, transferId.toString(), item: item)),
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
            onPressed: _busy
                ? null
                : () => _runAction(() => _promptMissing(transferId.toString(),
                    maxQty: qtyInt - 1, item: item)),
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
}

String _fmtNum(dynamic v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null) return '${v ?? ''}';
  return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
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
