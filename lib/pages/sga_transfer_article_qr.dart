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
  List<Map<String, dynamic>>? _validation;

  // Modo: 'pegar' (por defecto) o 'escanear'
  String _mode = 'pegar';
  final TextEditingController _idController = TextEditingController();

  // QR
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? _qrController;
  Barcode? _qrResult;

  @override
  void dispose() {
    _qrController?.dispose();
    _idController.dispose();
    super.dispose();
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

  Future<void> _promptMissing(String transferId, {required int maxQty}) async {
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
              Navigator.of(ctx).pop();
              _updateGroupState(6, transferId, saved: ctrl.text);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateGroupState(int state, String transferId,
      {String saved = '0'}) async {
    if (transferId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID de transferencia no disponible')),
      );
      return;
    }
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/group/$transferId',
        jsonData:
            FormData.fromMap({'status_id': state.toInt(), 'saved': saved}),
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
                                      onPressed: () => _updateGroupState(
                                          5, transferId.toString()),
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
