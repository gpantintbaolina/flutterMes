import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/comments_component.dart';
import 'package:flutter_application_1/components/expansion_tile_component.dart';
import 'package:flutter_application_1/components/files_list_component.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/components/replacement_list_component_gmao_operation.dart';

import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/select_multiple_component.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_button_with_icon_children.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/dialog_loader.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/hooks/return_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:go_router/go_router.dart';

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
  List<Map> taskss = [];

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
        notes.text = register?['description_order'] ?? '';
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Comentario añadido correctamente'));
      }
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

  List<Widget> tasks() {
    List<Widget> tasksToDo = [];
    if (formRaw['data']?['tasks'] != null) {
      List<Map> normalize = [];
      for (var element in formRaw['data']['tasks']) {
        normalize.add({
          'Tarea': element['description_task'],
          'Tipo': element['maintenance_task_type']['name'],
          '#select': false,
        });
      }
      setState(() {
        taskss = normalize;
      });
      for (var element in taskss) {
        tasksToDo.add(Padding(
          padding: const EdgeInsets.all(8.0),
          child: ItemMesDataTable(
              setState: setState,
              element: element,
              listCard: taskss,
              select: true,
              selectHandler: (a) {
                print(a);
                // setState(() {
                //   taskss = a;
                // });
              },
              rowRaw: listFlex(
                  keys: element.keys.toList(),
                  values: element.values.toList(),
                  longString: 25,
                  context: context)),
        ));
      }
    }

    // ItemMesDataTable(setState: setState, element: element, listCard: listCard, rowRaw: rowRaw)
    return tasksToDo;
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
              child: ButtonElevatorComponent(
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
                  colorString: Theme.of(context).colorScheme.background,
                  child: 'Iniciar'));
        default:
          return Column(
            // mainAxisAlignment: MainAxisAlignment.center,
            // direction: Axis.horizontal,
            children: [
              isPause
                  ? ButtonElevatorComponent(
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
                      child: 'Reanudar',
                      colorString: Theme.of(context).colorScheme.background,
                    )
                  : const SizedBox.shrink(),
              isExecutting
                  ? ButtonElevatorComponent(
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
                      child: 'Pausar',
                      colorString: Theme.of(context).colorScheme.background,
                    )
                  : const SizedBox.shrink(),
              ButtonElevatorComponent(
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
                colorString: Theme.of(context).colorScheme.background,
                child: 'Finalizado',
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
                label: traslate(context: context, code: 'MSINPUT05')),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 200),
            child: Wrap(
              children: [
                // TextButtonWithIcon(label: 'Recambios', icon: Icons.list_alt, onClick: () {
                //   showDialogComponent(context, content: ,)
                // },),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: ExpansionTileComponent(
                      childTitle: const TextButtonWithIconChildren(
                        label: 'Tareas',
                        icon: Icons.list_alt,
                        offBorder: true,
                        // width: 300,
                        // onClick: () {},
                      ),
                      children: tasks()),
                ),
                replacement
                        .where((element) => element['status'] == true)
                        .toList()
                        .isEmpty
                    ? const SizedBox.shrink()
                    : SelectMultipleComponent(
                        allItems: replacement
                            .where((element) => element['status'] == true)
                            .toList(),
                        label: 'Recambios'),
                CommentsComponent(
                  allItems: comments,
                  sendComment: handleSendComment,
                  label: 'Comentarios',
                  onChanged: (a) {},
                ),
                files.isEmpty
                    ? const SizedBox.shrink()
                    : FilesListDocuments(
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
                  onClick: () async {
                    try {
                      // ignore: use_build_context_synchronously
                      final response = await GetHttpClientCustom().getUrl(
                        context: context,
                        urlPath: 'api/v1/gmao/spDemand/order/${widget.id}',
                      );
                      final register = response['data'];
                      // setState(() {
                      //   location.text = register;
                      // });
                      if (register.isEmpty) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              snackBarFinalError(
                                  'Esta operación no cuenta con solicitudes de recambio'));
                        }
                      } else {
                        if (mounted) {
                          context.go(
                              '/auth/module/gmao_view_technical/list/request/replacements/${widget.id}');
                        }
                      }
                    } on String catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(snackBarFinalError(e));
                      }
                    }
                  },
                )
              ],
            ),
          ),
        ],
        goBack: true,
        codeTitle: 'Operaciones',
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        floatingActionButton: valueState == 4 || valueState == null
            ? const SizedBox.shrink()
            : Container(
                padding: const EdgeInsets.all(16),
                width: MediaQuery.of(context).size.width,
                height: valueState == 11 ? 80 : 200,
                decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSecondary),
                child: SingleChildScrollView(
                  child: Column(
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
                                        returnBack(context);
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
