import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:finger_painter/finger_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/image_to_file.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/interfaces_frontend/epis_assigment_interface.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:image/image.dart' as img;

class EpisAssigmentListPage extends StatefulWidget {
  const EpisAssigmentListPage({super.key});

  @override
  State<EpisAssigmentListPage> createState() => _EpisAssigmentListPageState();
}

class _EpisAssigmentListPageState extends State<EpisAssigmentListPage> {
  Image? image;
  late PainterController painterController;
  bool reloader = true;
  late int currentEpisAssigmentID;
  File? fileToSend;
  List<EpisAssigmentInterface> episAssigment = [];
  int? companySelected;
  late File doc;
  int futureTc2 = 0;
  Uint8List painting01 = Uint8List(0);
  Map? currentTc2Map;
  Map? futureTc2Map;
  TextEditingController docText = TextEditingController();
  GlobalKey keyPaint = GlobalKey();

  convertToJpg(File inputFile, String outputPath) {
    // Leer la imagen desde el archivo
    final image = img.decodeImage(inputFile.readAsBytesSync());

    // Convertir la imagen a formato JPG
    final jpg = img.encodeJpg(image!);

    // Guardar la imagen JPG en el archivo de salida
    return File(outputPath).writeAsBytesSync(jpg);
  }

  handleUpDoc() async {
    try {
      // final formData = FormData.fromMap({'sign': await addOneFile(file: file)});
      final formData = FormData.fromMap({
        'sign': MultipartFile.fromBytes(
          painting01,
          filename: 'miarchivo.bin',
        )
      });
      if (mounted) {
        await GetHttpClientCustom().postDio(
            context: context,
            urlPath:
                'api/v1/personal/epis/assignment/sign/$currentEpisAssigmentID',
            jsonData: formData);
      }
      if (mounted) {
        closeDialog(context);
        setState(() {
          reloader = !reloader;
        });
        snackBarFinalSuccessful('Se ha firmado el documento correctamente');
      }
    } on DioException catch (e) {
      // final Map jsonRes = jsonDecode(e.message ?? '{}');
      // if (mounted) {
      //   ScaffoldMessenger.of(context)
      //       .showSnackBar(snackBarFinalError(jsonRes['data']));
      // }
    }
  }

  httpEpisAssigments() async {
    try {
      final respose = await GetHttpClientCustom().getUrl(
        context: context,
        mounted: mounted,
        urlPath: 'api/v1/personal/epis/assignment/list',
      );
      final List res = respose['data'];
      final List<EpisAssigmentInterface> data = res.map((e) {
        return EpisAssigmentInterface.fromJson(e);
      }).toList();
      setState(() {
        episAssigment = data;
      });
    } on String catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: e);
      }
    }
  }

  httpQuestionGETtc2Company() async {
    try {
      final respose = await GetHttpClientCustom().getUrl(
        context: context,
        mounted: mounted,
        urlPath: 'api/v1/prl/cae/$companySelected/tc2',
      );
      final Map res = respose['data'];
      final Map? ccurrentTc2 = res['currentTc2'];
      final Map? ffutureTc2 = res['futureTc2'];

      if (ccurrentTc2 == null) {
        setState(() {
          futureTc2 = 0;
        });
      } else {
        if (ffutureTc2 == null) {
          setState(() {
            futureTc2 = 1;
            currentTc2Map = ccurrentTc2;
          });
        } else {
          setState(() {
            futureTc2 = 2;
            currentTc2Map = ccurrentTc2;
            futureTc2Map = ffutureTc2;
          });
        }
      }
    } on String catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: e);
      }
    }
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    painterController = PainterController();
    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   httpEpisAssigments();
    // });
  }

  // SelectComponent(
  //     label: 'Empresa',
  //     onChanged: (a) {
  //       setState(() {
  //         companySelected = a;
  //       });
  //       httpQuestionGETtc2Company();
  //     },
  //     items: episAssigment.map((e) {
  //       return DropdownMenuItem(
  //           value: e.id, child: TextSingleComponent(textContent: e.name));
  //     }).toList(),
  //     value: companySelected),
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Asignación de EPIS',
      urlGet: 'api/v1/personal/epis/assignment/list',
      longstring: 50,
      reload: reloader,
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'Fecha de entrega': element['deliver'],
          'Fecha de expiración': element?['expiration'] ?? '',
          'Epi': element?['episepis']?['alt_name'] ?? '',
          // 'Documento': element['document'] == null
          //     ? const SizedBox.shrink()
          //     : ButtonElevatorComponent(
          //         onPressed: () {
          //           downloadFile(url: element['document'], context: context);
          //         },
          //         child: 'Descargar Documento',
          //         colorBg: Theme.of(context).colorScheme.surface,
          //       ),
          'Acciones': ButtonElevatorComponent(
            child: 'Firmar Documento',
            colorBg: Theme.of(context).colorScheme.surface,
            onPressed: () {
              setState(() {
                currentEpisAssigmentID = element['id'];
              });
              showDialogComponent(context,
                  title: const TitleComponent(
                    textContent: 'Firma de epis',
                    size: 16,
                  ),
                  content: Column(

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
                              onPressed: () {
                                setState(() {
                                  image = null;
                                  painterController.clearContent();
                                });
                              },
                              child: 'Reiniciar firma',
                              colorBg: Theme.of(context).colorScheme.onSurface,
                              colorString:
                                  Theme.of(context).colorScheme.surface,
                            ),
                            ButtonElevatorComponent(
                              onPressed: () async {
                                RenderRepaintBoundary boundary =
                                    keyPaint.currentContext!.findRenderObject()
                                        as RenderRepaintBoundary;
                                var image = await boundary.toImage(
                                    pixelRatio:
                                        3.0); // Ajusta el pixelRatio según sea necesario
                                var byteData = await image.toByteData(
                                    format: ImageByteFormat.png);
                                setState(() {
                                  painting01 = byteData!.buffer.asUint8List();
                                });
                                handleUpDoc();
                              },
                              child: 'Enviar',
                              colorString:
                                  Theme.of(context).colorScheme.surface,
                            ),
                          ],
                        )
                      ]));
            },
          )

          // 'gp_type': element?['type']?['name_maintenancetype'] ?? '',
          // 'gp_state': element?['status']?['name_status'] ?? '',
          // 'MSDRLS07': element?['individual']?['asset']?['name_asset'] ?? '',
          // 'gp_hours_estimated': element?['estimated_time'] ?? '',
          // 'MSINPUT05': element?['description_order'] ?? '',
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
    );
  }
}
