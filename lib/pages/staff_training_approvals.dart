import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:finger_painter/finger_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/box_constraints.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:path_provider/path_provider.dart';

class StaffTrainingApprovals extends StatefulWidget {
  const StaffTrainingApprovals({super.key});

  @override
  State<StaffTrainingApprovals> createState() => _StaffTrainingApprovalsState();
}

class _StaffTrainingApprovalsState extends State<StaffTrainingApprovals> {
  bool reloder = false;
  int? currentID;
  Image? image;
  late PainterController painterController;
  GlobalKey keyPaint = GlobalKey();
  Uint8List painting01 = Uint8List(0);

  @override
  void initState() {
    super.initState();
    painterController = PainterController();
  }

  handleUpDoc({required Uint8List uint8List}) async {
    try {
      final docFilex = await transform(uint8List);
      final formData =
          FormData.fromMap({'worker_sign': await addOneFile(file: docFilex)});
      // final formData = FormData.fromMap({
      //   'worker_sign': MultipartFile.fromBytes(
      //     painting01,
      //     filename: 'miarchivo.bin',
      //   )
      // });

      if (mounted) {
        await GetHttpClientCustom().postDio(
            context: context,
            urlPath: 'api/v1/personal/training/approval/sign/$currentID',
            jsonData: formData);
      }
      if (mounted) {
        Navigator.pop(context);
        setState(() {
          reloder = !reloder;
        });
        snackBarFinalSucessFull(context: context, e: 'Firma realizada');
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Future<File> transform(Uint8List imageInUnit8List) async {
    //  imageInUnit8List = // store unit8List image here ;
    final tempDir = await getTemporaryDirectory();
    File file = await File('${tempDir.path}/sign_$currentID.png').create();
    file.writeAsBytesSync(imageInUnit8List);
    return file;
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Realización de formación',
      urlGet: 'api/v1/personal/training/approval/list',
      reload: reloder,
      longstring: 50,
      onClick: (element) async {
        // await RoutesV2().gmaoRequestsCrud(
        //     context: context,
        //     idForm: element['gp_id'],
        //     statusText: element['gp_state']);
        // setState(() {
        //   reloder = !reloder;
        // });
      },
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'Denominación': element?['programming']?['training']?['name'],
          'Porcentaje de asistencia': '${element['att_pct']}%',
          'Calificación': element['result'],
          'Fecha de finalización': element['finish_date'],
          'Detalles': element['details'] ?? '',
          // element['worker_sign_url'].toString().isEmpty
          'Acciones': 1 == 1
              ? ButtonElevatorComponent(
                  child: 'Firmar Documento',
                  colorBg: Theme.of(context).colorScheme.surface,
                  onPressed: () {
                    setState(() {
                      currentID = element['id'];
                    });
                    showDialogComponent(context,
                        title: const TitleComponent(
                          textContent: 'Firma de documento',
                          size: 16,
                        ),
                        content: Container(
                          constraints: box,
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              // crossAxisAlignment: CrossAxisAlignment.center,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                RepaintBoundary(
                                  key: keyPaint,
                                  child: Painter(
                                    controller: painterController,
                                    backgroundColor: Colors.white,
                                    onDrawingEnded: (bytes) async {
                                      setState(() {});
                                    },
                                    size: const Size(double.infinity, 250),
                                    // child: Image.asset('assets/map.png', fit: BoxFit.cover),
                                  ),
                                ),
                                Column(
                                  children: [
                                    ButtonElevatorComponent(
                                      onPressed: () async {
                                        RenderRepaintBoundary boundary =
                                            keyPaint.currentContext!
                                                    .findRenderObject()
                                                as RenderRepaintBoundary;
                                        var image = await boundary.toImage(
                                            pixelRatio:
                                                3.0); // Ajusta el pixelRatio según sea necesario

                                        var byteData = await image.toByteData(
                                            format: ImageByteFormat.png);
                                        setState(() {
                                          painting01 =
                                              byteData!.buffer.asUint8List();
                                        });
                                        handleUpDoc(uint8List: painting01);
                                      },
                                      child: 'Enviar',
                                      colorString:
                                          Theme.of(context).colorScheme.surface,
                                    ),
                                    ButtonElevatorComponent(
                                      onPressed: () {
                                        setState(() {
                                          image = null;
                                          painterController.clearContent();
                                        });
                                      },
                                      child: 'Reiniciar firma',
                                      colorBg: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      colorString:
                                          Theme.of(context).colorScheme.surface,
                                    ),
                                  ],
                                )
                              ]),
                        ));
                  },
                )
              : const SizedBox.shrink()
          // 'gp_type': element?['type']?['name_maintenancetype'] ?? '',
          // 'gp_state': element?['status']?['name_status'] ?? '',
          // 'Hora': element?['hour_request'] ?? '',
          // 'Fecha': element?['date_request'] ?? '',
          // 'MSDRLS07': element?['individual']?['asset']?['name_asset'] ?? '',
          // 'Solicitante': element?['staff']?['fullname'] ?? '',
          // 'gp_priority': element?['priority']?['name_priority'] ?? '',
          // 'gp_type_maintenance_2':
          //     element?['maintype']?['name_maintenancetype'] ?? '',
          // 'Notas': element?['description_request'] ?? '',
          // 'Motivo': element?['rejection_reason'] ?? ''
          // 'gp_priority': element['priority']['name_priority'] ?? '',
        };
      },
    );
  }
}
