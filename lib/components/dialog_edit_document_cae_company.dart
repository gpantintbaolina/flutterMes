import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/radio_button.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/services/httpClient.dart';

List<String> caducateDocument = ['No', 'Sí'];

Future showDialogEditDocumentCaeCompany(BuildContext context,
    {Widget? title,
    required Map document,
    required int idCompany,
    required int idTypeDocument}) async {
  return await showDialog(
      context: context,
      builder: (context) {
        // bool editStatus = workerDocument == null ? false : true;
        TextEditingController dateString =
            TextEditingController(text: document['expired_date']);
        String caducateDocumentCurrent =
            document['expired_date'] == null || document['expired_date'] == ''
                ? caducateDocument[0]
                : caducateDocument[1];
        bool deleteDoc = false;
        String? urlDoc = document['url'];
        // String caducateDocumentCurrent = workerDocument == null
        //     ? caducateDocument[0]
        //     : workerDocument['expired_date'] == null ||
        //             workerDocument['expired_date'] == ''
        //         ? caducateDocument[0]
        //         : caducateDocument[1];
        // String? urlDoc = workerDocument == null ? null : workerDocument['url'];
        // TextEditingController dateString = TextEditingController(
        //     text:
        //         workerDocument == null ? null : workerDocument['expired_date']);
        TextEditingController documentString = TextEditingController(
            text: document['url'].toString().split('/').last);

        Future<String> handleUpDoc(File doc) async {
          final formData =
              FormData.fromMap({'file': await addOneFile(file: doc)});
          final Response response = await GetHttpClientCustom().postDio(
              // ignore: use_build_context_synchronously
              context: context,
              loader: true,
              urlPath: 'api/v1/prl/cae/upload?uid=businesses',
              jsonData: formData);
          final register = jsonDecode(response.data)['data'];
          return register['url'];
        }

        handlePutDocumentInCompany() async {
          try {
            // ignore: use_build_context_synchronously
            // api/v1/prl/cae/workers/documents/validate/2848?uid=workers
            await GetHttpClientCustom().postUrl(
                context: context,
                loader: true,
                urlPath: 'api/v1/prl/cae/businesses/documents?uid=businesses',
                jsonData: {
                  'url': urlDoc,
                  'prl_cae_business_id': idCompany,
                  'expired_date': caducateDocumentCurrent == caducateDocument[1]
                      ? dateString.text
                      : null,
                  'prl_cae_document_type_id': idTypeDocument,
                  '_method': 'PUT'
                });
            // ignore: use_build_context_synchronously
            closeDialog(context);
          } on String catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
            }
          }
        }

        return StatefulBuilder(builder: (context, setState) {
          return AlertDialog(
            title: Row(
              children: [
                TextButton(
                    onPressed: () {
                      closeDialog(context);
                    },
                    child: const Icon(Icons.close)),
                title ?? const SizedBox.shrink()
              ],
            ),
            content: SizedBox(
              width: MediaQuery.of(context).size.width,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      child: const TextSingleComponent(
                          fontWeight: FontWeight.bold,
                          textContent: '¿El documento caduca?'),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: RadioButtonComponent(
                              textContent: caducateDocument[0],
                              value: caducateDocumentCurrent,
                              groupValue: caducateDocument[0],
                              onChanged: (a) {
                                setState(() {
                                  caducateDocumentCurrent = caducateDocument[0];
                                });
                                // updateWidget(a);
                              }),
                        ),
                        Expanded(
                          child: RadioButtonComponent(
                              textContent: caducateDocument[1],
                              value: caducateDocumentCurrent,
                              groupValue: caducateDocument[1],
                              onChanged: (a) {
                                setState(() {
                                  caducateDocumentCurrent = caducateDocument[1];
                                });
                                // updateWidget(a);
                              }),
                        )
                      ],
                    ),
                    Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          child: TextFieldComponent(
                            label: 'Clasificación técnica',
                            controller: documentString,
                            prefixIcon: const Icon(Icons.document_scanner),
                            onTap: () async {
                              final File? doc = await docUp();
                              if (doc != null) {
                                final String url = await handleUpDoc(doc);
                                setState(() {
                                  documentString.text = url.split('/').last;
                                  urlDoc = url;
                                });
                              }
                            },
                          ),
                        ),
                        caducateDocumentCurrent == caducateDocument[1]
                            ? Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8.0),
                                child: TextFieldComponent(
                                    label: 'Seleccione una fecha',
                                    controller: dateString,
                                    onTap: () async {
                                      final DateTime? datePick =
                                          await datePickerCustom(context);
                                      if (datePick != null) {
                                        setState(() {
                                          dateString.text = datePick
                                              .toIso8601String()
                                              .split('T')[0];
                                        });
                                      }
                                    }),
                              )
                            : const SizedBox.shrink(),
                        deleteDoc == false
                            ? TextSingleComponent(
                                textContent:
                                    'Estado del documento: ${document['status']['name']}')
                            : const SizedBox.shrink(),
                        deleteDoc == false
                            ? Row(
                                children: [
                                  Expanded(
                                      child: ButtonElevatorComponent(
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                    child: 'Descargar',
                                    onPressed: () {
                                      downloadFile(
                                          url: document['url'],
                                          context: context);
                                    },
                                  )),
                                  Expanded(
                                      child: TextButtonWithIcon(
                                          onClick: () {
                                            setState(() {
                                              documentString.text = '';
                                              deleteDoc = true;
                                              urlDoc = null;
                                            });
                                          },
                                          label: 'Eliminar',
                                          icon: Icons.delete))
                                ],
                              )
                            : const SizedBox.shrink(),
                        // caducateDocumentCurrent == caducateDocument[1]
                        //     ? Padding(
                        //         padding:
                        //             const EdgeInsets.symmetric(vertical: 8.0),
                        //         child: TextFieldComponent(
                        //             label: 'Seleccione una fecha',
                        //             controller: dateString,
                        //             onTap: () async {
                        //               final DateTime? datePick =
                        //                   await datePickerCustom(context);
                        //               if (datePick != null) {
                        //                 setState(() {
                        //                   dateString.text = datePick
                        //                       .toIso8601String()
                        //                       .split('T')[0];
                        //                 });
                        //               }
                        //             }),
                        //       )
                        //     : const SizedBox.shrink(),
                      ],
                    ),
                    Column(
                      children: [
                        ButtonElevatorComponent(
                          child: 'Actualizar',
                          onPressed: handlePutDocumentInCompany,
                          colorString: Theme.of(context).colorScheme.surface,
                        )
                      ],
                    )
                  ],
                ),
              ),
            ),
          );
        });
      });
}
