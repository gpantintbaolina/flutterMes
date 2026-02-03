import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';

class SgaOrderPreparationForm extends StatefulWidget {
  const SgaOrderPreparationForm({super.key});

  @override
  State<SgaOrderPreparationForm> createState() =>
      _SgaOrderPreparationFormState();
}

class _SgaOrderPreparationFormState extends State<SgaOrderPreparationForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? _qrController;
  String? _lastScanned;
  Map<String, int>? _parsedData;
  String? _errorMsg;

  @override
  void dispose() {
    _qrController?.dispose();
    super.dispose();
  }

  void _showError(String msg) {
    setState(() {
      _errorMsg = msg;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  bool _isValidPayload(Map<String, dynamic> m) {
    const requiredKeys = [
      'warehouse_id',
      'location_inner_id',
      'article_id',
    ];
    for (final k in requiredKeys) {
      if (!m.containsKey(k)) return false;
      final v = m[k];
      if (v is! int) return false; // all values must be int
    }
    return true;
  }

  Future<void> findeRegisterByQr(
      {required int warehouseId,
      required int locationInnerId,
      required int articleId}) async {
    try {
      await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/warehouses/stocks/find/$articleId/$warehouseId/$locationInnerId',
        loader: true,
      );
      if (!mounted) return;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo encontrar el registro')),
      );
    }
  }

  Map<String, int> _toIntMap(Map<String, dynamic> m) {
    return m.map((key, value) => MapEntry(key, value as int));
  }

  void _handleScan(String? code) async {
    if (code == null || code.trim().isEmpty) {
      _showError('QR vacío o inválido');
      return;
    }
    if (_lastScanned == code) return; // evita reprocesar el mismo código
    _lastScanned = code;
    try {
      final decoded = jsonDecode(code);
      if (decoded is! Map<String, dynamic>) {
        _showError('Formato inválido: se esperaba un objeto JSON');
        return;
      }
      if (!_isValidPayload(decoded)) {
        _showError('JSON inválido: faltan campos o no son int');
        return;
      }
      final asInt = _toIntMap(decoded);
      await _qrController?.pauseCamera();
      setState(() {
        _parsedData = asInt;
        _errorMsg = null;
      });
      findeRegisterByQr(
        warehouseId: asInt['warehouse_id']!,
        locationInnerId: asInt['location_inner_id']!,
        articleId: asInt['article_id']!,
      );
    } catch (e) {
      _showError('No se pudo interpretar el QR como JSON');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        SizedBox(
          height: 260,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: QRView(
              key: qrKey,
              onQRViewCreated: (ctrl) {
                _qrController = ctrl;
                ctrl.scannedDataStream.listen((scanData) {
                  _handleScan(scanData.code);
                });
              },
              onPermissionSet: (ctrl, p) {
                if (!p) _showError('Permiso de cámara denegado');
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: () async {
                await _qrController?.resumeCamera();
                setState(() {
                  _lastScanned = null;
                });
              },
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Reescanear'),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () async {
                final hasFlash = await _qrController?.getFlashStatus();
                if (hasFlash != null) {
                  await _qrController?.toggleFlash();
                  setState(() {});
                }
              },
              icon: const Icon(Icons.flash_on),
              label: const Text('Flash'),
            ),
          ],
        ),
        if (_errorMsg != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorMsg!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (_parsedData != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('JSON válido escaneado:'),
                  const SizedBox(height: 8),
                  Text(jsonEncode(_parsedData)),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
