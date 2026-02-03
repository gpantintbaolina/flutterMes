// ignore_for_file: use_build_context_synchronously

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';

class GmaoAsset2ListPage extends StatefulWidget {
  const GmaoAsset2ListPage({super.key});

  @override
  State<GmaoAsset2ListPage> createState() => _GmaoAsset2ListPageState();
}

class _GmaoAsset2ListPageState extends State<GmaoAsset2ListPage> {
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  List justListThis = [];
  QRViewController? controller;
  pauseQR() {
    if (Platform.isAndroid) {
      controller!.pauseCamera();
    } else if (Platform.isIOS) {
      controller!.resumeCamera();
    }
  }

  getAssetByQr(code) async {
    try {
      return await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/gmao/asset2/qr/$code',
      );
    } on DioException {
      rethrow;
    }
  }

  handleQrAsset(Barcode scanData) async {
    try {
      final isThereAsset = await getAssetByQr(scanData.code);
      if (mounted && isThereAsset?['data']?['id'] != null) {
        setState(() {
          justListThis = [isThereAsset['data']];
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            'Este activo cuenta con un código QR Invalido, Revise o intente nuevamente.'));
      }
    }
  }

  void _onQRViewCreated(QRViewController qr, BuildContext context) {
    controller = qr;
    qr.scannedDataStream.listen((scanData) async {
      handleQrAsset(scanData);
      pauseQR();
      closeDialog(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      child: MesDataTablePage(
        codeTitle: 'Activos',
        urlGet: 'api/v1/gmao/asset2/individualList',
        longstring: 30,
        updateList: justListThis,
        widgetsAppbar: [
          TextButton(
              onPressed: () async {
                await showDialogComponent(context,
                    content: SizedBox(
                      width: 300,
                      height: 300,
                      child: QRView(
                        key: qrKey,
                        onQRViewCreated: (QRViewController qr) {
                          _onQRViewCreated(qr, context);
                        },
                      ),
                    ));
              },
              child: Icon(
                Icons.qr_code,
                color: Theme.of(context).colorScheme.surface,
              ))
        ],
        format: (element) {
          return {
            'gp_id': element?['id'] ?? '',
            'Nombre': element?['asset']?['name_asset'] ?? '',
            'Tipo': element?['asset']?['asset_type']?['name'] ?? '',
            'MSINPUT05': element?['asset']?['descrption_asset'] ?? '',
            'Ubicación': element?['location']?['alternative_name'],
            'Código QR': element?['codeCompanyQR'] ?? '',
            'Marca': element?['asset']?['brand'] ?? '',
            // 'gp_type': element?['type']?['name_maintenancetype'] ?? '',
            // 'gp_state': element?['status']?['name_status'] ?? '',
            // 'MSDRLS07': element?['individual']?['asset']?['name_asset'] ?? '',
            // 'gp_hours_estimated': element?['estimated_time'] ?? '',
            // 'Técnico/Proveedor': element?['executor']?['providers']
            //         ?['business_name'] ??
            //     element?['executor']?['staff']?['fullname'] ??
            //     '',
            // 'Solicitante': element?['staff']?['fullname'] ?? '',
            // 'gp_priority': element?['priority']?['name_priority'] ?? '',
            // 'gp_type_maintenance_2':
            //     element?['type']?['name_maintenancetype'] ?? '',
            // // 'gp_priority': element['priority']['name_priority'] ?? '',
            // 'Fecha de inicio estimada': element?['start_date'] ?? '',
            // 'Fecha de inicio real': element?['start_date'] ?? '',
            // 'Fecha de finalización real': element?['start_date'] ?? '',
          };
        },
      ),
    );
  }
}
