import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_component_up_document_cae_worker.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/hooks/download_file.dart';

class CaeDocumentInterfaceWorker {
  final int id;
  final String code;
  final String description;
  final Map? futureDocument;
  final Map? workerDocument;
  final int restriction;
  CaeDocumentInterfaceWorker({
    this.futureDocument,
    this.workerDocument,
    required this.code,
    required this.id,
    required this.description,
    required this.restriction,
  });

  factory CaeDocumentInterfaceWorker.fromJson(Map<String, dynamic> json) {
    return CaeDocumentInterfaceWorker(
        id: json['id'],
        code: json['code'],
        description: json['description'],
        futureDocument: json['futureDocument']?['url'] == null
            ? null
            : json['futureDocument'],
        workerDocument: json['workerDocument']?['url'] == null
            ? null
            : json['workerDocument'],
        restriction: json['restriction']);
  }

  Map<String, dynamic> toJsonFormWorker(
      {required BuildContext context,
      required int idWorker,
      required Function updateDocuments}) {
    return {
      'ID': id,
      'Código': code,
      'Estado': workerDocument != null
          ? workerDocument!['status']!['name']
          : 'Pendiente de carga',
      'Restriccion': restriction == 0 ? 'No' : 'Sí',
      'Descripción': description,
      'Fecha de caducidad': futureDocument != null &&
              futureDocument!['expired_date'] != null
          ? futureDocument!['expired_date']
          : workerDocument != null && workerDocument!['expired_date'] != null
              ? workerDocument!['expired_date']
              : 'No tiene',
      'Restringe el acceso': restriction == 1 ? 'Sí' : 'No',
      'Documento': futureDocument != null
          ? ButtonElevatorComponent(
              colorBg: Theme.of(context).colorScheme.surface,
              child: 'Descargar archivo',
              onPressed: () {
                downloadFile(url: futureDocument!['url'], context: context);
              })
          : workerDocument == null
              ? 'Sin subir'
              : ButtonElevatorComponent(
                  colorBg: Theme.of(context).colorScheme.surface,
                  child: 'Descargar archivo',
                  onPressed: () {
                    downloadFile(url: workerDocument!['url'], context: context);
                  }),
      'Acciones': TextButton(
          child: Icon(
              workerDocument == null ? Icons.document_scanner : Icons.edit,
              color: Theme.of(context).colorScheme.surface),
          onPressed: () async {
            if (workerDocument == null) {
              await showDialogComponentUpDocumentoCaeWorker(
                idTypeDocument: id,
                idWorker: idWorker,
                handleGetDocuments: updateDocuments,
                context,
                title: const TitleComponent(
                  textContent: 'Subir documento',
                  size: 12,
                ),
              );
              updateDocuments();
            } else {
              await showDialogComponentUpDocumentoCaeWorker(
                workerDocument: workerDocument,
                idTypeDocument: id,
                idWorker: idWorker,
                handleGetDocuments: updateDocuments,
                context,
                title: const TitleComponent(
                  textContent: 'Subir documento',
                  size: 12,
                ),
              );
              updateDocuments();
            }
          }),
    };
  }
}
