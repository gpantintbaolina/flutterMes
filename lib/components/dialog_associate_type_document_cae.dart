import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_type_document.dart';
import 'package:flutter_application_1/services/httpClient.dart';

Future showDialogAssociateTypeDocumentCae(BuildContext context,
    {required List<CaeTypeDocument> caeTypeDocument,
    Widget? title,
    required idCompany}) async {
  return await showDialog(
      context: context,
      builder: (context) {
        final GlobalKey<FormState> formKey = GlobalKey<FormState>();
        int? valueDoc;

        // api/v1/prl/cae/documents/types/link?uid=businesses
        handleAssocieDoc() async {
          try {
            // api/v1/prl/cae/workers/documents/validate/2848?uid=workers
            await GetHttpClientCustom().postUrl(
                context: context,
                loader: true,
                urlPath: 'api/v1/prl/cae/documents/types/link?uid=businesses',
                jsonData: {
                  'business_id': idCompany,
                  'document_type_id': 1,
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
            content: Form(
              key: formKey,
              child: SizedBox(
                width: MediaQuery.of(context).size.width,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          SelectComponent(
                            label: 'Tipo de documento',
                            validator: Validators().noNullField,
                            items: caeTypeDocument
                                .map((e) => DropdownMenuItem(
                                    value: e.id,
                                    child: TextSingleComponent(
                                        textContent: e.description)))
                                .toList(),
                            value: valueDoc,
                            onChanged: (a) {
                              setState(() {
                                valueDoc = a;
                              });
                            },
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          ButtonElevatorComponent(
                            child: 'Agregar',
                            onPressed: () {
                              if (formKey.currentState?.validate() == true) {
                                handleAssocieDoc();
                              }
                            },
                            colorString: Theme.of(context).colorScheme.surface,
                          )
                        ],
                      )
                    ],
                  ),
                ),
              ),
            ),
          );
        });
      });
}
