import 'package:card_swiper/card_swiper.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_active_document_company.dart';
import 'package:flutter_application_1/components/dialog_associate_type_document_cae.dart';
import 'package:flutter_application_1/components/dialog_edit_document_cae_company.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_document_interface_company.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_personal_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_type_document.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/final/error_message.dart';

class CaeCompaniesDocumentsList extends StatefulWidget {
  final int id;
  final int idType;
  const CaeCompaniesDocumentsList(
      {super.key, required this.id, required this.idType});

  @override
  State<CaeCompaniesDocumentsList> createState() =>
      _CaeCompaniesDocumentsListState();
}

class _CaeCompaniesDocumentsListState extends State<CaeCompaniesDocumentsList> {
  int? initValueState;
  int? valueState;
  List<DropdownMenuItem> state = [];
  TextEditingController name = TextEditingController();
  TextEditingController firstLastName = TextEditingController();
  TextEditingController secondLastName = TextEditingController();
  TextEditingController dni = TextEditingController();
  TextEditingController dateEnter = TextEditingController();
  TextEditingController workplace = TextEditingController();
  TextEditingController workstation = TextEditingController();
  CaeWorker? caeWorker;
  List<CaeDocumentCompanyInterface> documents = [];
  List<CaeTypeDocument> caeTypeDocument = [];
  int? valueTypeDocument;
  bool reloader = false;
  handleGetWorker() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/prl/cae/workers/${widget.id}',
      );
      final register = response['data'];
      final caeRawWoker = CaeWorker.fromJson(register);
      setState(() {
        caeWorker = caeRawWoker;
        name.text = caeRawWoker.name;
        firstLastName.text = caeRawWoker.firstLastName;
        secondLastName.text = caeRawWoker.secondLastName;
        dni.text = caeRawWoker.dni;
        dateEnter.text = caeRawWoker.admissionDate;
        workstation.text = caeRawWoker.workstation;
        valueState = caeRawWoker.status;
        initValueState = caeRawWoker.status;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }
  // api/v1/prl/cae/upload?uid=workers

  handleGetType() async {
    try {
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath:
            'api/v1/prl/cae/documents/types?paginate=100000&active=1&down_at=true&origin_id[]=1&origin_id[]=2&origin_id[]=4&business_id=${widget.id}&uid=businesses',
      );
      final List register = response['data']['data'];
      setState(() {
        caeTypeDocument =
            register.map((e) => CaeTypeDocument.fromJson(e)).toList();
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  // api/v1/prl/cae/documents/types/link?uid=workers
  handlePutTypeDocument() async {
    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postUrl(
          context: context,
          loader: true,
          urlPath: 'api/v1/prl/cae/documents/types/link?uid=workers',
          jsonData: {
            'worker_id': widget.id,
            'document_type_id': valueTypeDocument,
            '_method': 'PUT'
          });
      if (mounted) {
        handleGetType();
        handleGetDocuments();
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Tipo de documento actualizado'));
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleStatusWorker() async {
    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postDio(
          context: context,
          loader: true,
          urlPath: 'api/v1/prl/cae/workers/${widget.id}/admin?uid=workers',
          jsonData: FormData.fromMap(
              {'active': valueState.toString(), '_method': 'PUT'}));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Estado actualizado'));
        handleGetWorker();
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleGetDocuments() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: true,
        // api/v1/prl/cae/businesses/19/documents/list
        urlPath: 'api/v1/prl/cae/businesses/${widget.id}/documents/list',
      );
      final List register = response['data'];
      setState(() {
        documents = register
            .map((e) => CaeDocumentCompanyInterface.fromJson(e))
            .toList();
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      handleGetDocuments();
      handleGetType();
    });
  }

  @override
  Widget build(BuildContext context) {
    // showLoaderComponent(context);
    return Swiper(
      itemCount: 2,
      // itemCount: 10,
      outer: false,
      itemBuilder: (context, index) {
        return MesDataTablePage(
            listHeadersWidgets: index == 1
                ? [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(40, 16, 40, 0),
                      child: ButtonElevatorComponent(
                          colorString: Theme.of(context).colorScheme.surface,
                          onPressed: () async {
                            // final res = await ;
                            showDialogAssociateTypeDocumentCae(
                              context,
                              idCompany: widget.id,
                              caeTypeDocument: caeTypeDocument,
                              title: const TitleComponent(
                                textContent: 'Asociar tipo de documento',
                                size: 12,
                              ),
                            );
                          },
                          child: 'Asociar tipo de documento'),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(40, 0, 40, 0),
                      child: ButtonElevatorComponent(
                          colorString: Theme.of(context).colorScheme.surface,
                          colorBg: Theme.of(context).colorScheme.onSurface,
                          onPressed: () async {
                            await showDialogActiveDocumentCompany(context,
                                documents: documents, idCompany: widget.id);
                            handleGetDocuments();
                            handleGetType();
                            setState(() {
                              reloader = !reloader;
                            });
                          },
                          child: 'Activar o desactivar documento'),
                    )
                  ]
                : [],
            codeTitle:
                index == 1 ? 'Todos los documentos' : 'Documentos por validar',
            loader: false,
            reload: reloader,
            urlGet: 'api/v1/prl/cae/businesses/documents/${widget.id}',
            moreFilters: index == 1
                ? '&business_type=${widget.idType}'
                : '&business_type=${widget.idType}&status=approval_pending',
            format: (element) {
              return {
                'gp_id': element['id'],
                'Código': element['code'],
                'Tipo': element['description'],
                'Documento':
                    element['documentToRead'] == null ? 'Sin subir' : 'N/A',
                'Solicitante': element['origin']['name'],
                'Acciones': ButtonElevatorComponent(
                  onPressed: () async {
                    if (element['to_read'] == null) {
                      await showDialogEditDocumentCaeCompany(context,
                          document: element['businessDocument'],
                          idCompany: widget.id,
                          idTypeDocument: element['id']);
                    } else {
                      downloadFile(
                          url: element['documentToRead']['url'],
                          context: context);
                    }
                  },
                  child: element['to_read'] == null
                      ? 'Editar documento'
                      : 'Leer Documento',
                  colorBg: element['to_read'] == null
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.surface,
                  colorString: element['to_read'] == null
                      ? Theme.of(context).colorScheme.surface
                      : Theme.of(context).colorScheme.primary,
                )
              };
            });
      },
    );
  }
}
