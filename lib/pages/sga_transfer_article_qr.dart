import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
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
  List<Map<String, dynamic>>? _validation;

  // Modo: 'pegar' (por defecto) o 'escanear'
  String _mode = 'pegar';
  final TextEditingController _idController = TextEditingController();

  // Almacenes (para ubicación interna)
  List<dynamic> _apiOptions = [];

  // QR
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? _qrController;
  Barcode? _qrResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouseOptions();
    });
  }

  @override
  void dispose() {
    _qrController?.dispose();
    _idController.dispose();
    super.dispose();
  }

  Future<void> _fetchWarehouseOptions() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list',
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      if (mounted) setState(() => _apiOptions = data);
    } catch (_) {}
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    return opts.map((o) {
      if (o is Map) {
        final val = o['id'] ?? o['value'] ?? o['code'] ?? o;
        final label =
            (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
                .toString();
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
  }

  /// Muestra dialog de ubicación temporal y ejecuta [onConfirm] con el id seleccionado.
  Future<void> _showLocationDialog(
    Map<String, dynamic> item, {
    required Future<void> Function(dynamic locationId) onConfirm,
  }) async {
    dynamic dialogSelectedLocation;
    final warehouseToId = item['id_warehouse_to'];

    final locations = _apiOptions
        .where((a) => a['id'] == warehouseToId)
        .map((o) => o['locations_into_warehouse'])
        .where((x) => x != null)
        .expand((x) => x is List ? x : [x])
        .where((y) => y['location_types_id'] == 5)
        .toList();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Ubicación temporal'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextSingleComponent(
                    textContent:
                        'Indique a cual ubicación interna deberá guardarse.'),
                const SizedBox(height: 12),
                SelectComponent(
                  label: 'Ubicación interna',
                  items: _buildItems(locations),
                  value: dialogSelectedLocation,
                  onChanged: (v) {
                    setDialogState(() => dialogSelectedLocation = v);
                  },
                  validator: (v) => v == null ? 'Requerido' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (dialogSelectedLocation == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Seleccione una ubicación interna')),
                  );
                  return;
                }
                Navigator.of(ctx).pop();
                await onConfirm(dialogSelectedLocation);
              },
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ),
    );
  }

  void _onQRViewCreated(QRViewController controller) {
    _qrController = controller;
    controller.scannedDataStream.listen((scanData) {
      setState(() {
        _qrResult = scanData;
      });
      // Pausar tras primer lectura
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
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/group/$id',
        loader: true,
      );
      print(res);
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
    }
  }

  Future<void> _promptMissing(String transferId,
      {required int maxQty, required Map<String, dynamic> item}) async {
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Faltaron artículos'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Cantidad recibida (máx: $maxQty)',
              border: const OutlineInputBorder(),
            ),
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              if (n == null || n < 0) return 'Ingrese un número válido';
              if (n > maxQty) return 'No puede ser mayor a $maxQty';
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              final savedText = ctrl.text;
              Navigator.of(ctx).pop();
              _showLocationDialog(
                item,
                onConfirm: (locationId) => _updateGroupState(
                  6,
                  transferId,
                  saved: savedText,
                  locationId: locationId,
                ),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateGroupState(int state, String transferId,
      {String saved = '0', dynamic locationId}) async {
    if (transferId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID de transferencia no disponible')),
      );
      return;
    }
    try {
      final map = <String, dynamic>{
        'status_id': state.toInt(),
        'saved': saved,
      };
      if (locationId != null) {
        map['location_id'] = locationId;
      }
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/group/$transferId',
        jsonData: FormData.fromMap(map),
        loader: true,
      );
      if (!mounted) return;
      await _validateAndNext();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo actualizar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      goBack: true,
      codeTitle: 'Transferencias de artículos SGA',
      widgetList: [
        Stepper(
          currentStep: _currentStep,
          controlsBuilder: (context, details) {
            if (_currentStep == 0) {
              return Row(
                children: [
                  ElevatedButton(
                    onPressed: _validateAndNext,
                    child: const Text('Continuar'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => setState(() => _mode = 'pegar'),
                    child: const Text('Cancelar'),
                  ),
                ],
              );
            }
            return const SizedBox.shrink();
          },
          steps: [
            Step(
              title: const Text('Paso 1'),
              subtitle: const Text('Seleccione método de ingreso'),
              isActive: _currentStep >= 0,
              state: _currentStep > 0 ? StepState.complete : StepState.indexed,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RadioListTile<String>(
                    title: const Text('Pegar ID de transferencia'),
                    value: 'pegar',
                    groupValue: _mode,
                    onChanged: (v) async {
                      setState(() => _mode = v ?? 'pegar');
                      await _qrController?.stopCamera();
                      _qrResult = null;
                    },
                  ),
                  RadioListTile<String>(
                    title: const Text('Escanear código QR'),
                    value: 'escanear',
                    groupValue: _mode,
                    onChanged: (v) async {
                      setState(() => _mode = v ?? 'escanear');
                      await _qrController?.resumeCamera();
                    },
                  ),
                  const SizedBox(height: 8),
                  if (_mode == 'pegar') ...[
                    TextFormField(
                      controller: _idController,
                      decoration: const InputDecoration(
                        labelText: 'ID de transferencia',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ] else ...[
                    SizedBox(
                      height: 260,
                      child: QRView(
                        key: _qrKey,
                        onQRViewCreated: _onQRViewCreated,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Detectado: ${_qrResult?.code ?? '-'}'),
                  ],
                ],
              ),
            ),
            Step(
              title: const Text('Paso 2'),
              subtitle: const Text('Validación'),
              isActive: _currentStep >= 1,
              state: _currentStep >= 1 ? StepState.editing : StepState.indexed,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ID: '
                      '${_mode == 'escanear' ? (_qrResult?.code ?? '-') : (_idController.text.trim().isEmpty ? '-' : _idController.text.trim())}'),
                  const SizedBox(height: 12),
                  if (_validation == null)
                    const Text('Esperando validación...')
                  else if (_validation!.isEmpty)
                    const Text('Sin resultados')
                  else
                    Column(
                      children: _validation!.map((item) {
                        final article = item['article'];
                        final transferId = item['id'];
                        final desc = (article is Map)
                            ? (article['short_desc']?.toString() ?? '')
                            : '';
                        final qty = item['quantity']?.toString() ?? '';
                        final date = item['transfer_date']?.toString() ?? '';
                        final status = item['status']?.toString() ?? '';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(desc,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text('Cantidad: $qty'),
                                Text('Fecha: $date'),
                                Text('Estado: En proceso'),
                                const SizedBox(height: 8),
                                Wrap(
                                  children: [
                                    ElevatedButton(
                                      onPressed: () => _showLocationDialog(
                                        item,
                                        onConfirm: (locationId) =>
                                            _updateGroupState(
                                                5, transferId.toString(),
                                                locationId: locationId),
                                      ),
                                      child: const Text('Recibido'),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: () => _updateGroupState(
                                          2, transferId.toString()),
                                      child: const Text('Denegado'),
                                    ),
                                    const SizedBox(width: 8),
                                    if (int.parse(qty) > 1)
                                      OutlinedButton(
                                        onPressed: () => _promptMissing(
                                          transferId.toString(),
                                          maxQty: int.parse(qty) == 1
                                              ? 1
                                              : (int.parse(qty) - 1),
                                          item: item,
                                        ),
                                        child: const Text('Faltaron artículos'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
