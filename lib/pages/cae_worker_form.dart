import 'package:card_swiper/card_swiper.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/cae_status_worker.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_document_interface_worker.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_personal_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_type_document.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/final/error_message.dart';

class CaeWorkerForm extends StatefulWidget {
  final int id;
  const CaeWorkerForm({super.key, required this.id});

  @override
  State<CaeWorkerForm> createState() => _CaeWorkerFormState();
}

class _CaeWorkerFormState extends State<CaeWorkerForm> {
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
  List<CaeDocumentInterfaceWorker> documents = [];
  List<CaeTypeDocument> caeTypeDocument = [];
  int? valueTypeDocument;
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
      // ignore: use_build_context_synchronously

      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath:
            'api/v1/prl/cae/documents/types?paginate=100000&active=1&down_at=true&origin_id[]=3&origin_id[]=5&worker_id=${widget.id}&uid=workers',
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
        urlPath: 'api/v1/prl/cae/workers/documents/${widget.id}',
      );
      final List register = response['data']['data'];
      setState(() {
        documents = register
            .map((e) => CaeDocumentInterfaceWorker.fromJson(e))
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
      handleGetWorker();
      handleGetDocuments();
      handleGetType();
      setState(() {
        state = caeStatusWorkers
            .map((e) => DropdownMenuItem(
                value: e.id, child: TextSingleComponent(textContent: e.name)))
            .toList();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseAppBar(
        goBackBool: true,
        titleCode: 'Editar trabajador',
      ),
      body: SizedBox(
          width: MediaQuery.of(context).size.width,
          child: Swiper(
            itemCount: 2,
            // itemCount: 10,
            outer: false,
            itemBuilder: (context, index) {
              return index == 0
                  ? Container(
                      margin: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Row(
                            children: [
                              Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: TitleComponent(
                                  textContent: 'Datos básicos:',
                                  size: 12,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: SelectComponent(
                                label: 'gp_state',
                                value: valueState,
                                items: state,
                                onChanged: (a) async {
                                  await showDialogComponent(context,
                                      title: const Flexible(
                                        child: TitleComponent(
                                          textContent:
                                              'Activar/Deshabilitar el trabajador',
                                          size: 16,
                                        ),
                                      ),
                                      content: SizedBox(
                                        height: 200,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const TextSingleComponent(
                                                fontWeight: FontWeight.bold,
                                                textAlign: TextAlign.center,
                                                textContent:
                                                    '¿Esta seguro que desea deshabilitar este trabajador?'),
                                            Column(children: [
                                              ButtonElevatorComponent(
                                                  onPressed: () async {
                                                    await handleStatusWorker();
                                                    closeDialog(context);
                                                  },
                                                  colorString: Theme.of(context)
                                                      .colorScheme
                                                      .surface,
                                                  child: 'Actualizar'),
                                              ButtonElevatorComponent(
                                                  colorBg: Theme.of(context)
                                                      .colorScheme
                                                      .onSurface,
                                                  colorString: Theme.of(context)
                                                      .colorScheme
                                                      .surface,
                                                  onPressed: () {
                                                    closeDialog(context);
                                                  },
                                                  child: 'Cancelar')
                                            ]),
                                          ],
                                        ),
                                      ));
                                  // if (abc == null) {
                                  //   setState(() {
                                  //     valueState = initValueState;
                                  //   });
                                  // }
                                }),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: TextFieldComponent(
                                enabled: false,
                                controller: name,
                                label: 'Nombre'),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Flex(
                              direction: Axis.horizontal,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: TextFieldComponent(
                                        enabled: false,
                                        controller: firstLastName,
                                        label: 'Primer apellido'),
                                  ),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: TextFieldComponent(
                                        enabled: false,
                                        controller: secondLastName,
                                        label: 'Segundo apellido'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Flex(
                              direction: Axis.horizontal,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: TextFieldComponent(
                                        enabled: false,
                                        controller: dni,
                                        label: 'DNI'),
                                  ),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: TextFieldComponent(
                                        enabled: false,
                                        controller: dateEnter,
                                        label: 'Fecha de ingreso'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: TextFieldComponent(
                                enabled: false,
                                controller: workstation,
                                label: 'Puesto de trabajo'),
                          ),
                          // TextSingleComponent(
                          //     fontStyle: FontStyle.italic,
                          //     textContent: 'Deslice para ver los más'),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      child: Container(
                        margin: const EdgeInsets.all(24),
                        child: Column(
                          // direction: Axis.vertical,
                          // spacing: 8,
                          // runSpacing: 8,
                          children: [
                            SelectComponent(
                                label: 'Tipo de documento',
                                onChanged: (a) {
                                  setState(() {
                                    valueTypeDocument = a;
                                  });
                                },
                                items: caeTypeDocument
                                    .map((e) => DropdownMenuItem(
                                        value: e.id,
                                        child: TextSingleComponent(
                                            textContent: e.description)))
                                    .toList(),
                                value: valueTypeDocument),
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              child: ButtonElevatorComponent(
                                  colorString:
                                      Theme.of(context).colorScheme.surface,
                                  onPressed: () {
                                    if (valueTypeDocument == null) {
                                      snackBarFinalErrorFull(
                                          context: context,
                                          e: 'Debes seleccionar un tipo de documento');
                                    } else {
                                      handlePutTypeDocument();
                                    }
                                  },
                                  child: 'Enviar'),
                            ),
                            const Row(
                              children: [
                                Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: TitleComponent(
                                    textContent: 'Documentos:',
                                    size: 12,
                                  ),
                                ),
                              ],
                            ),
                            ...documents.map((e) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8.0),
                                child: ItemMesDataTable(
                                    setState: setState,
                                    element: const {},
                                    listCard: const [],
                                    rowRaw: listFlex(
                                        longString: 200,
                                        keys: e
                                            .toJsonFormWorker(
                                                updateDocuments:
                                                    handleGetDocuments,
                                                idWorker: widget.id,
                                                context: context)
                                            .keys
                                            .toList(),
                                        values: e
                                            .toJsonFormWorker(
                                                updateDocuments:
                                                    handleGetDocuments,
                                                idWorker: widget.id,
                                                context: context)
                                            .values
                                            .toList(),
                                        context: context)),
                              );
                            })
                          ],
                        ),
                      ),
                    );
            },
          )),
    );
  }
}
