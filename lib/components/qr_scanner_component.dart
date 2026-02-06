import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:flutter_application_1/interfaces_frontend/incidets_sga.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class QrScannerComponent extends StatefulWidget {
  final ValueChanged<List<IncidetsSga>> onIncidentsScanned;
  final int? debugIncidentId;

  const QrScannerComponent({
    super.key,
    required this.onIncidentsScanned,
    this.debugIncidentId,
  });

  @override
  State<QrScannerComponent> createState() => _QrScannerComponentState();
}

class _QrScannerComponentState extends State<QrScannerComponent> {
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? _qrController;
  String? _lastScanned;
  String? errorMsg;
  List<IncidetsSga> incidentsSgaList = [];

  @override
  void initState() {
    super.initState();
    if (widget.debugIncidentId != null) {
      // If debugIncidentId is provided, directly call the API
      WidgetsBinding.instance.addPostFrameCallback((_) {
        callShowIncidentApi(widget.debugIncidentId!);
      });
    }
  }

  @override
  void dispose() {
    _qrController?.dispose();
    super.dispose();
  }

  void _showError(String msg) {
    setState(() {
      errorMsg = msg;
    });
    ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(msg));
  }

  void _handleScan(String? code) async {
    if (code == null || code.trim().isEmpty) {
      _showError('QR vacío o inválido');
      return;
    }

    if (_lastScanned == code) return;
    _lastScanned = code;
    try {
      final decoded = jsonDecode(code);
      print('query code: $decoded');
      if (decoded is Map) {
        await _qrController?.pauseCamera();
        print('Código escaneado: $decoded');
        final int idIncident = int.parse('${decoded['id_incident']}');
        callShowIncidentApi(idIncident);
      } else {
        _showError('QR no contiene un JSON válido');
      }
    } catch (e) {
      _showError('No se pudo interpretar el QR');
    }
  }

  Future<void> callShowIncidentApi(int idIncidentlocal) async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/incidents/$idIncidentlocal',
        loader: true,
      );

      if (!mounted) return;
      final data = res['data'];
      final IncidetsSga incident = IncidetsSga.fromJson(data);
      print('Incident data: $incident');
      setState(() {
        final index = incidentsSgaList.indexWhere((i) => i.id == incident.id);
        if (index != -1) {
          incidentsSgaList[index] = incident;
        } else {
          incidentsSgaList.add(incident);
        }
        widget.onIncidentsScanned(incidentsSgaList);
      });
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        snackBarFinalError(errorMessage(e)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo encontrar el incidente')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.debugIncidentId != null) {
      return const SizedBox.shrink(); // Hide QR scanner in debug mode
    }

    return Column(
      children: [
        SizedBox(
          height: 220,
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
        const SizedBox(height: 8),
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
      ],
    );
  }
}
