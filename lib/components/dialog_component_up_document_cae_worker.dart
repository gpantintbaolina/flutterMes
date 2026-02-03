import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/radio_button.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/services/httpClient.dart';

List<String> caducateDocument = ['No', 'Sí'];

Future showDialogComponentUpDocumentoCaeWorker(BuildContext context,
    {Widget? title,
    Map? workerDocument,
    required idWorker,
    required idTypeDocument,
    required Function handleGetDocuments}) async {
  return await showDialog(
      context: context,
      builder: (context) {
        final GlobalKey<FormState> formKey = GlobalKey<FormState>();
        bool editStatus = workerDocument == null ? false : true;
        TextEditingController explainReject = TextEditingController();
        int? statusDocument;
        String caducateDocumentCurrent = workerDocument == null
            ? caducateDocument[0]
            : workerDocument['expired_date'] == null ||
                    workerDocument['expired_date'] == ''
                ? caducateDocument[0]
                : caducateDocument[1];
        String? urlDoc = workerDocument == null ? null : workerDocument['url'];
        TextEditingController dateString = TextEditingController(
            text:
                workerDocument == null ? null : workerDocument['expired_date']);
        TextEditingController documentString = TextEditingController(
            text: workerDocument == null
                ? null
                : workerDocument['url'].toString().split('/').last);

        Future<String> handleUpDoc(File doc) async {
          final formData =
              FormData.fromMap({'file': await addOneFile(file: doc)});
          final Response response = await GetHttpClientCustom().postDio(
              // ignore: use_build_context_synchronously
              context: context,
              loader: true,
              urlPath: 'api/v1/prl/cae/upload?uid=workers',
              jsonData: formData);
          final register = jsonDecode(response.data)['data'];
          return register['url'];
        }

        handlePutDocumentInWoker() async {
          try {
            // ignore: use_build_context_synchronously
            // api/v1/prl/cae/workers/documents/validate/2848?uid=workers
            await GetHttpClientCustom().postUrl(
                context: context,
                loader: true,
                urlPath: 'api/v1/prl/cae/workers/documents?uid=workers',
                jsonData: {
                  'url': urlDoc,
                  'prl_cae_worker_id': idWorker,
                  'expired_date': caducateDocumentCurrent == caducateDocument[1]
                      ? dateString.text
                      : null,
                  'prl_cae_document_type_id': idTypeDocument,
                  '_method': 'PUT'
                });
            // ignore: use_build_context_synchronously
            closeDialog(context);
          } on DioException catch (e) {
            // ignore: use_build_context_synchronously
            ScaffoldMessenger.of(context)
                .showSnackBar(snackBarFinalError(errorMessage(e)));
          }
        }

        handlePutStatusDocument() async {
          try {
            // ignore: use_build_context_synchronously
            await GetHttpClientCustom().putUrl(
                context: context,
                loader: true,
                urlPath:
                    'api/v1/prl/cae/workers/documents/validate/${workerDocument!['id']}?uid=workers',
                jsonData: {
                  'expired_date':
                      dateString.text == '' ? null : dateString.text,
                  'reason': explainReject.text,
                  'status_id': statusDocument,
                });
            // ignore: use_build_context_synchronously
            closeDialog(context);
          } on DioException catch (e) {
            // ignore: use_build_context_synchronously
            ScaffoldMessenger.of(context)
                .showSnackBar(snackBarFinalError(errorMessage(e)));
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
                    Column(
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
                                      caducateDocumentCurrent =
                                          caducateDocument[0];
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
                                      caducateDocumentCurrent =
                                          caducateDocument[1];
                                    });
                                    // updateWidget(a);
                                  }),
                            )
                          ],
                        ),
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
                                  urlDoc = url;
                                  documentString.text = url.split('/').last;
                                });
                              }
                            },
                          ),
                        ),
                        editStatus == true
                            ? Row(
                                children: [
                                  Expanded(
                                      child: ButtonElevatorComponent(
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                    child: 'Descargar',
                                    onPressed: () {
                                      downloadFile(
                                          url: workerDocument!['url'],
                                          context: context);
                                    },
                                  )),
                                  Expanded(
                                      child: TextButtonWithIcon(
                                          onClick: () {
                                            setState(() {
                                              caducateDocumentCurrent =
                                                  caducateDocument[0];
                                              urlDoc = null;
                                              dateString.text = '';
                                              documentString.text = '';
                                              editStatus = false;
                                            });
                                          },
                                          label: 'Eliminar',
                                          icon: Icons.delete))
                                ],
                              )
                            : const SizedBox.shrink(),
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
                      ],
                    ),
                    Column(
                      children: [
                        editStatus == true
                            ? Form(
                                key: formKey,
                                child: Column(children: [
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8.0),
                                    child: TextFieldComponent(
                                      label: 'Motivo de rechazo',
                                      controller: explainReject,
                                      validator: Validators().noNullField,
                                    ),
                                  ),
                                  ButtonElevatorComponent(
                                    child: 'Rechazar',
                                    onPressed: () {
                                      if (formKey.currentState?.validate() ==
                                          true) {
                                        setState(() {
                                          statusDocument = 4;
                                        });
                                        handlePutStatusDocument();
                                      }
                                    },
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                    colorBg:
                                        Theme.of(context).colorScheme.onSurface,
                                  ),
                                  ButtonElevatorComponent(
                                    child: 'Aprobar',
                                    onPressed: () {
                                      setState(() {
                                        statusDocument = 3;
                                      });
                                      handlePutStatusDocument();
                                    },
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                  )
                                ]),
                              )
                            : const SizedBox.shrink(),
                        ButtonElevatorComponent(
                          child: editStatus == true ? 'Actualizar' : 'Agregar',
                          onPressed: handlePutDocumentInWoker,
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
