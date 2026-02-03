import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_company_interface.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/final/error_message.dart';

class CaeWorkersTc2 extends StatefulWidget {
  const CaeWorkersTc2({super.key});

  @override
  State<CaeWorkersTc2> createState() => _CaeWorkersTc2State();
}

class _CaeWorkersTc2State extends State<CaeWorkersTc2> {
  List<CaeCompany> caeCompany = [];
  int? companySelected;
  late File doc;
  int futureTc2 = 0;
  Map? currentTc2Map;
  Map? futureTc2Map;
  TextEditingController docText = TextEditingController();

  handleUpDoc(File file) async {
    try {
      final formData = FormData.fromMap({
        'business_id': companySelected,
        'is_future': futureTc2,
        'file': await addOneFile(file: file)
      });
      if (mounted) {
        await GetHttpClientCustom().postDio(
            context: context,
            urlPath: 'api/v1/prl/cae/tc2?uid=workers',
            jsonData: formData);
        // ignore: use_build_context_synchronously
        // ScaffoldMessenger.of(context)
        //     .showSnackBar(snackBarFinalSuccessful('Documento adjuntado'));
        httpQuestionGETtc2Company();
      }
    } on DioException catch (e) {
      final Map jsonRes = jsonDecode(e.message ?? '{}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(jsonRes['data']));
      }
    }
  }

  httpQuestionUsers() async {
    try {
      final respose = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/prl/cae/business/list?filter=%7B%7D&paginate=9999&uid=workers',
      );
      final List res = respose['data']['data'];
      final List<CaeCompany> data = res.map((e) {
        return CaeCompany.fromJson(e);
      }).toList();
      setState(() {
        caeCompany = data;
      });
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  httpQuestionGETtc2Company() async {
    try {
      final respose = await GetHttpClientCustom().getDio(
        context: context,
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
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      httpQuestionUsers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      codeTitle: 'Subir documento',
      goBack: true,
      widgetList: [
        SelectComponent(
            label: 'Empresa',
            onChanged: (a) {
              setState(() {
                companySelected = a;
              });
              httpQuestionGETtc2Company();
            },
            items: caeCompany.map((e) {
              return DropdownMenuItem(
                  value: e.id, child: TextSingleComponent(textContent: e.name));
            }).toList(),
            value: companySelected),
        futureTc2 == 0 || futureTc2 == 1
            ? Padding(
                padding: const EdgeInsets.only(top: 16.0),
                child: TextFieldComponent(
                  label: futureTc2 == 0 ? 'Subir TC2' : 'Subir Futuro TC2',
                  controller: docText,
                  onTap: () async {
                    if (companySelected == null) {
                      snackBarFinalErrorFull(
                          context: context,
                          e: 'Debes seleccionar primero una empresa');
                    } else {
                      final document = await docUp();
                      if (document != null) {
                        setState(() {
                          doc = document;
                          docText.text = document.path.split('/').last;
                        });
                        handleUpDoc(doc);
                      }
                    }
                  },
                  prefixIcon: const Icon(
                    Icons.document_scanner_outlined,
                  ),
                ),
              )
            : const SizedBox.shrink(),
        currentTc2Map != null
            ? Padding(
                padding: EdgeInsets.only(top: futureTc2 == 2 ? 16 : 8),
                child: ButtonElevatorComponent(
                  onPressed: () async {
                    downloadFile(url: currentTc2Map!['url'], context: context);
                  },
                  child: 'Descargar Actual TC2',
                  colorString: Theme.of(context).colorScheme.surface,
                ),
              )
            : const SizedBox.shrink(),
        futureTc2Map != null
            ? Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: ButtonElevatorComponent(
                    onPressed: () async {
                      downloadFile(url: futureTc2Map!['url'], context: context);
                    },
                    colorString: Theme.of(context).colorScheme.surface,
                    child: 'Descargar TC2 Futuro'),
              )
            : const SizedBox.shrink()
      ],
    );
  }
}
