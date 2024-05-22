import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/comments_component.dart';
import 'package:flutter_application_1/components/files_list_component.dart';
import 'package:flutter_application_1/components/replacement_list_component_gmao_operation.dart';

import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/select_multiple_component.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/dialog_loader.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class GmaoOperationsEditPage extends StatefulWidget {
  final int id;
  const GmaoOperationsEditPage({super.key, required this.id});

  @override
  State<GmaoOperationsEditPage> createState() => _GmaoOperationsEditPageState();
}

class _GmaoOperationsEditPageState extends State<GmaoOperationsEditPage> {
  // // /api/v1/gmao/order2/213
  late int idAssetInidivual;

  int? valuePriority;
  List<DropdownMenuItem> priority = [];

  int? valueState;
  List<DropdownMenuItem> state = [];
  int? valueReplacement;
  List<Map> replacement = [];

  List<Map> comments = [];
  List<Map> files = [];

  TextEditingController assetIndividual = TextEditingController();
  TextEditingController location = TextEditingController();
  TextEditingController typeAsset = TextEditingController();
  TextEditingController requestPerson = TextEditingController();
  TextEditingController level = TextEditingController();
  TextEditingController dateRequest = TextEditingController();
  // TextEditingController replacement = TextEditingController();
  TextEditingController notes = TextEditingController();
  DateTime? pauseTime;
  String? hs;
  Map formRaw = {};
  int? idAssetGeneral;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // getAssets();
      config();
    });
  }

  config() async {
    dialogLoader(context);
    handleGetPriority();
    handleGetStatus();
    handleGetComments();
    await handleGetReplacement();
    await handleRegister();
    if (mounted) {
      closeDialog(context);
    }
  }

  // api/v1/gmao/status/list
  handleGetStatus() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/status/list',
      );
      final register = response['data'];
      final List<DropdownMenuItem> listRaw = [];
      for (var element in register) {
        listRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name_status'],
            // ignore: use_build_context_synchronously
            colorString: Theme.of(context).colorScheme.outline,
          ),
        ));
      }
      setState(() {
        state = listRaw;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleGetComments() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/message/order/${widget.id}',
      );
      final register = response['data'];
      final List<Map> listRaw = [];
      for (var element in register) {
        listRaw.add({
          'id': element['id'],
          'message': element['message'],
          'username': element['user']['name'] +
              ' ' +
              element['user']['first_last_name'],
          'create_at': element['date_time']
        });
      }
      setState(() {
        comments = listRaw;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleFiles(Map register) {
    setState(() {
      files = [];
    });

    final List filesRaw = register['file'] != null && register['file'] != ''
        ? jsonDecode(register['file'])
        : [];

    for (var element in filesRaw) {
      setState(() {
        files.add(element);
      });
    }
  }

  handleRegister() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/order2/${widget.id}',
      );
      final register = response['data'];
      final List replacementRaw = register['order_spare_parts'] ?? [];
      for (var element in replacementRaw) {
        final int replacem = replacement.indexWhere(
            (elementx) => elementx['id'] == element?["spare_part"]?['id']);
        if (replacem > 0) {
          setState(() {
            replacement[replacem]['status'] = true;
          });
        }
        // setState(() {
        //   chipsReplacement.add(
        //       {'id': element['id'], 'name': element['spare_part']['name']});
        // });
      }
      handleFiles(register);

      setState(() {
        formRaw = response;
        idAssetInidivual = register['individual']['id'];
        assetIndividual.text = register['individual']['asset']['name_asset'];
        requestPerson.text = register?['staff']?['fullname'] ?? '';
        valuePriority = register?['priority_id'];
        valueState = register?['status_id'];
        level.text = register?['severity']?['name'] ?? '';
        dateRequest.text = register?['start_date'] ?? '';
        notes.text = register?['observations'] ?? '';
        pauseTime = DateTime.tryParse(register['date_pause_time']);
        hs = register['hs'];
        idAssetGeneral = register['individual']['asset']['id'];
        // valueReplacement?.addAll(listRaw);
        // status = register?['status_id']?['name'] ?? '';
        // assetIndividual.text = register['individual']['asset']['name_asset'];
      });
      await handleLocation();
      await handleTypeAsset();
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleTypeAsset() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/asset2/individual/$idAssetInidivual',
      );
      final register = response['data'];
      setState(() {
        typeAsset.text = register;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleSendComment(String message) async {
    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postUrl(
          context: context,
          // loader: false,
          urlPath: 'api/v1/gmao/message/create',
          jsonData: {'order_id': widget.id, 'message': message});
      await handleGetComments();
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleLocation() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/individual/location/$idAssetInidivual',
      );
      final register = response['data'];
      setState(() {
        location.text = register;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleUpDoc(File? file) async {
    try {
      // await GetHttpClientCustom().upImage(
      //     context: context,
      //     loader: false,
      //     // isFormData: true,
      //     imageFile: file ?? File(''),
      //     method: 'PUT',
      //     key: 'file',
      //     urlPath: 'api/v1/gmao/order2/${widget.id}',
      //     jsonData: {
      //       ...formRaw['data'],
      //       ...{
      //         'status_order': 7,
      //       }
      //     });

      await GetHttpClientCustom().putUrl(
          context: context,
          urlPath: 'api/v1/gmao/order2/${widget.id}',
          jsonData: {'file': file!.openRead()});

      // await GetHttpClientCustom().postImage(
      //     context: context,
      //     urlPath: 'api/v1/gmao/order2/${widget.id}',
      //     formData: FormData.fromMap({
      //       ...formRaw,
      //       ...{'file[]': await MultipartFile.fromFile(file!.path)}
      //     }));

      print('sended ${file?.path}');
      handleRegister();
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleGetPriority() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/priority/list',
      );
      final register = response['data'];
      final List<DropdownMenuItem> listPriorityRaw = [];
      for (var element in register) {
        listPriorityRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name_priority'],
            // ignore: use_build_context_synchronously
            colorString: Theme.of(context).colorScheme.outline,
          ),
        ));
      }
      setState(() {
        priority = listPriorityRaw;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleGetReplacement() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/spareparts',
      );
      final register = response['data'];
      final List<Map> listRaw = [];
      for (var element in register) {
        listRaw.add(
            {'id': element['id'], 'name': element['name'], 'status': false});
      }
      setState(() {
        replacement = listRaw;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  FloatingActionButtonLocation? handleDirectionFloat() {
    if (valueState == null) {
      return null;
    } else {
      switch (valueState) {
        // Por iniciar
        case 4:
          return null;
        case 10:
          return FloatingActionButtonLocation.centerFloat;
        default:
          return FloatingActionButtonLocation.centerDocked;
      }
    }
  }

  Widget? handleFixedBtnWidget() {
    if (valueState == null) {
      return null;
    } else {
      final isPause = valueState == 6;
      final isExecutting = valueState == 7;
      switch (valueState) {
        // Por iniciar
        // case 11:
        case 4:
        case 11:
          return null;
        case 10:
          return SizedBox(
              // padding: const EdgeInsets.all(16),
              width: MediaQuery.of(context).size.width,
              child: ElevatedButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) {
                        return AlertDialog(
                          content: SizedBox(
                            width: 300,
                            height: 180,
                            child: Column(
                              children: [
                                Icon(
                                  Icons.sd_card_alert_rounded,
                                  size: 80,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const TextSingleComponent(
                                  fontWeight: FontWeight.bold,
                                  textContent:
                                      '¿Informacion del puesto de trabajo y EPIS necesarias para el trabajo?',
                                  textAlign: TextAlign.center,
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    // mainAxisAlignment:
                                    //     MainAxisAlignment.spaceBetween,
                                    children: [
                                      ElevatedButton(
                                          onPressed: () {
                                            closeDialog(context);
                                          },
                                          child: Text('Cancelar')),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(left: 8.0),
                                        child: ElevatedButton(
                                            onPressed: () async {
                                              final DateTime currentTime =
                                                  DateTime.timestamp();
                                              try {
                                                // ignore: use_build_context_synchronously
                                                GetHttpClientCustom().postUrl(
                                                    loader: false,
                                                    context: context,
                                                    urlPath:
                                                        'api/v1/gmao/order2/epis',
                                                    jsonData: {
                                                      'epis_approved': 1,
                                                      'id': widget.id,
                                                    });
                                                await GetHttpClientCustom().putUrl(
                                                    context: context,
                                                    urlPath:
                                                        'api/v1/gmao/order2/${widget.id}',
                                                    jsonData: {
                                                      'date_start_time':
                                                          currentTime
                                                              .toString(),
                                                      'date_pause_time':
                                                          currentTime
                                                              .toString(),
                                                      'status_id': 7,
                                                      'hs': '0',
                                                    });
                                                if (mounted) {
                                                  closeDialog(context);
                                                  handleRegister();
                                                }
                                              } on String catch (e) {
                                                if (mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                          snackBarFinalError(
                                                              e));
                                                }
                                              }
                                            },
                                            child: Text('Enviar')),
                                      )
                                    ],
                                  ),
                                )
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                  child: const Text('Iniciar')));
        default:
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              isPause
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: FloatingActionButton(
                        heroTag: "playbtn",
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        onPressed: () async {
                          final DateTime currentTime = DateTime.timestamp();
                          try {
                            // ignore: use_build_context_synchronously
                            await GetHttpClientCustom().putUrl(
                                context: context,
                                urlPath: 'api/v1/gmao/order2/${widget.id}',
                                jsonData: {
                                  'date_pause_time': currentTime.toString(),
                                  'status_id': 7,
                                  'hs': hs,
                                });
                            handleRegister();
                          } on String catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(snackBarFinalError(e));
                            }
                          }
                        },
                        child: Icon(Icons.play_arrow,
                            color: Theme.of(context).colorScheme.background),
                      ),
                    )
                  : const SizedBox.shrink(),
              isExecutting
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: FloatingActionButton(
                        heroTag: "pausebtn",
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        onPressed: () async {
                          final DateTime currentTime = DateTime.timestamp();
                          final difference =
                              currentTime.difference(pauseTime!).inSeconds;
                          try {
                            // ignore: use_build_context_synchronously
                            await GetHttpClientCustom().putUrl(
                                context: context,
                                // loader: false,
                                urlPath: 'api/v1/gmao/order2/${widget.id}',
                                jsonData: {
                                  'date_pause_time': currentTime.toString(),
                                  'status_id': 6,
                                  'hs': difference.toString()
                                });
                            await handleRegister();
                          } on String catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(snackBarFinalError(e));
                            }
                          }
                        },
                        child: Icon(Icons.pause,
                            color: Theme.of(context).colorScheme.background),
                      ),
                    )
                  : const SizedBox.shrink(),
              FloatingActionButton(
                heroTag: "releasebtn",
                backgroundColor: Theme.of(context).colorScheme.primary,
                onPressed: () async {
                  handleSend() async {
                    final DateTime currentTime = DateTime.timestamp();
                    final difference =
                        currentTime.difference(pauseTime!).inSeconds;
                    try {
                      // ignore: use_build_context_synchronously
                      await GetHttpClientCustom().putUrl(
                          context: context,
                          // loader: false,
                          urlPath: 'api/v1/gmao/order2/${widget.id}',
                          jsonData: {
                            'date_pause_time': currentTime.toString(),
                            'date_end_time': currentTime.toString(),
                            'status_id': 4,
                            'comments': notes.text,
                            'hs': difference.toString()
                          });
                      if (mounted) {
                        closeDialog(context);
                      }
                      await handleRegister();
                    } on String catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(snackBarFinalError(e));
                      }
                    }
                  }

                  showDialog(
                      context: context,
                      builder: (context) {
                        return AlertDialog(
                          content: SizedBox(
                            width: 300,
                            height: 115,
                            child: Column(
                              children: [
                                TextFieldComponent(
                                  label: 'Notas',
                                  controller: notes,
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: Row(
                                    // mainAxisAlignment:
                                    //     MainAxisAlignment.spaceBetween,
                                    children: [
                                      ElevatedButton(
                                          onPressed: () {
                                            closeDialog(context);
                                          },
                                          child: Text('Cancelar')),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(left: 8.0),
                                        child: ElevatedButton(
                                            onPressed: handleSend,
                                            child: Text('Enviar')),
                                      ),
                                    ],
                                  ),
                                )
                              ],
                            ),
                          ),
                        );
                      });
                },
                child: Icon(Icons.check,
                    color: Theme.of(context).colorScheme.background),
              ),
            ],
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
        crossAxisAlignment: CrossAxisAlignment.center,
        widgetList: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TextFieldComponent(
                enabled: false,
                controller: assetIndividual,
                label: traslate(context: context, code: 'MSGNRL09')),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TextFieldComponent(
                enabled: false,
                controller: location,
                label: traslate(context: context, code: 'gp_location')),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TextFieldComponent(
                enabled: false,
                controller: typeAsset,
                label: traslate(context: context, code: 'MSDRLS12')),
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
                        controller: requestPerson,
                        label: traslate(context: context, code: 'Solicitante')),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: SelectComponent(
                        label: 'gp_priority',
                        value: valuePriority,
                        items: priority,
                        onChanged: null),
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
                    child: SelectComponent(
                        label: 'gp_state',
                        value: valueState,
                        items: state,
                        onChanged: null),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: TextFieldComponent(
                        enabled: false,
                        controller: level,
                        label: traslate(context: context, code: 'gp_level')),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TextFieldComponent(
                enabled: false,
                controller: dateRequest,
                label: traslate(context: context, code: 'gp_request_date')),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TextFieldComponent(
                enabled: false,
                controller: notes,
                label: traslate(context: context, code: 'gp_notes')),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 200),
            child: Wrap(
              children: [
                SelectMultipleComponent(
                    allItems: replacement, label: 'Recambios'),
                CommentsComponent(
                  allItems: comments,
                  sendComment: handleSendComment,
                  label: 'Comentarios',
                  onChanged: (a) {},
                ),
                FilesListDocuments(
                    allItems: files,
                    sendComment: handleSendComment,
                    label: 'Documentos',
                    onChanged: (a) {},
                    upImageFromCamera: handleUpDoc),
                ReplacementListComponentGmaoOperations(
                  id: idAssetGeneral ?? 0,
                  idOrder: widget.id,
                  sendComment: handleSendComment,
                  label: 'Solicitar Recambios',
                  onChanged: (a) {},
                ),
                TextButtonWithIcon(
                  label: 'Solicitudes de recambio',
                  icon: Icons.request_page,
                  onClick: () {
                    showDialog(
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                            content: SizedBox(
                              width: 300,
                              child: MesDataTablePage(
                                  codeTitle: 'Solicitudes de recambio',
                                  listAll: true,
                                  baseApp: false,
                                  padding: 0,
                                  urlGet:
                                      'api/v1/gmao/spDemand/order/${widget.id}',
                                  format: (a) {
                                    return {
                                      'Recambio': a['spare_part']['name'],
                                      'Cantidad': a['quantity'],
                                      'Estado': a['status'],
                                      'Retiro de la orden':
                                          a['retirement_date'] == 0
                                              ? 'Pendiente'
                                              : 'Entregado'
                                    };
                                  }),
                            ),
                          );
                        });
                  },
                )
              ],
            ),
          ),
        ],
        goBack: true,
        codeTitle: 'Operaciones',
        // listWidgetBaseAppBar: [
        //   TextButton(
        //       onPressed: () {},
        //       child: Icon(
        //         Icons.photo_camera_back_sharp,
        //         color: Theme.of(context).colorScheme.background,
        //       ))
        // ],
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        floatingActionButton: valueState == 4
            ? const SizedBox.shrink()
            : Container(
                padding: const EdgeInsets.all(16),
                width: MediaQuery.of(context).size.width,
                height: valueState == 11 ? 80 : 150,
                decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSecondary),
                child: SingleChildScrollView(
                  child: Column(
                    // mainAxisAlignment: MainAxisAlignment.end,
                    // crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      handleFixedBtnWidget() ?? const SizedBox.shrink(),
                      valueState != 11
                          ? Container(
                              margin: const EdgeInsets.only(top: 16),
                              width: MediaQuery.of(context).size.width,
                              child: ElevatedButton(
                                  onPressed: () async {
                                    final DateTime currentTime =
                                        DateTime.timestamp();
                                    try {
                                      // ignore: use_build_context_synchronously
                                      await GetHttpClientCustom().putUrl(
                                          context: context,
                                          urlPath:
                                              'api/v1/gmao/order2/${widget.id}',
                                          jsonData: {
                                            'date_pause_time':
                                                currentTime.toString(),
                                            'status_id': 11,
                                            'hs': hs ?? '0',
                                          });
                                      if (mounted) {
                                        handleRegister();
                                      }
                                    } on String catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                                snackBarFinalError(e));
                                      }
                                    }
                                  },
                                  child: TextSingleComponent(
                                    textContent: 'Fin de jornada',
                                    colorString: Theme.of(context)
                                        .colorScheme
                                        .background,
                                  )),
                            )
                          : SizedBox(
                              width: MediaQuery.of(context).size.width,
                              child: ElevatedButton(
                                  onPressed: () async {
                                    final DateTime currentTime =
                                        DateTime.timestamp();
                                    try {
                                      // ignore: use_build_context_synchronously
                                      await GetHttpClientCustom().putUrl(
                                          context: context,
                                          urlPath:
                                              'api/v1/gmao/order2/${widget.id}',
                                          jsonData: {
                                            'date_pause_time':
                                                currentTime.toString(),
                                            'status_id': 7,
                                            'hs': hs ?? '0',
                                          });
                                      if (mounted) {
                                        handleRegister();
                                      }
                                    } on String catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                                snackBarFinalError(e));
                                      }
                                    }
                                  },
                                  child: TextSingleComponent(
                                    textContent: 'Continuar',
                                    colorString: Theme.of(context)
                                        .colorScheme
                                        .background,
                                  )),
                            )
                    ],
                  ),
                ),
              ));
  }
}
