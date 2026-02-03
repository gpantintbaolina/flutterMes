import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/checkbox_multiple_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_document_interface_company.dart';
import 'package:flutter_application_1/services/httpClient.dart';

Future showDialogActiveDocumentCompany(BuildContext context,
    {required List<CaeDocumentCompanyInterface> documents,
    required int idCompany}) async {
  List<CaeDocumentCompanyInterface> currentsDocuments = documents;

  List<Widget> loopCurrentDocuments(setState) {
    List<Widget> rawDocs = [];
    for (var i = 0; i < currentsDocuments.length; i++) {
      final element = currentsDocuments[i];
      rawDocs.add(CheckboxMultipleComponent(
        value: element.active == 1 ? true : false,
        onChanged: (a) {
          element.updateActive(actv: a == false ? 0 : 1);
          setState(() {
            currentsDocuments[i] = element;
          });
        },
        textContent: element.description,
      ));
    }
    return rawDocs;
  }

  handleUpdate() async {
    try {
      await GetHttpClientCustom().postUrl(
          context: context,
          loader: true,
          urlPath:
              'api/v1/prl/cae/businesses/$idCompany/documents/active?uid=businesses',
          jsonData: {
            'active': jsonEncode(currentsDocuments
                .where((e) => e.active == 1)
                .map((e) => e.id)
                .toList()),
            '_method': 'PUT'
          });

      if (context.mounted) {
        closeDialog(context);
      }
    } on String catch (e) {
      if (context.mounted) {
        snackBarFinalErrorFull(context: context, e: e);
      }
    }
  }

  return await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(builder: (context, setState) {
          return AlertDialog(
            title: Row(
              children: [
                TextButton(
                    onPressed: () {
                      closeDialog(context);
                    },
                    child: const Icon(Icons.close)),
                const TitleComponent(
                  textContent: 'Activar o desactivar documento',
                  size: 12,
                )
              ],
            ),
            content: SizedBox(
              width: MediaQuery.of(context).size.width,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        // Expanded(
                        //   child: RadioButtonComponent(
                        //       textContent: caducateDocument[0],
                        //       value: caducateDocumentCurrent,
                        //       groupValue: caducateDocument[0],
                        //       onChanged: (a) {
                        //         setState(() {
                        //           caducateDocumentCurrent = caducateDocument[0];
                        //         });
                        //         // updateWidget(a);
                        //       }),
                        // ),
                      ],
                    ),
                    Column(
                      children: [...loopCurrentDocuments(setState)],
                    ),
                    Column(
                      children: [
                        ButtonElevatorComponent(
                          child: 'Actualizar',
                          onPressed: handleUpdate,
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
