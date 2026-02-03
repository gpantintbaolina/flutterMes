import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/comments_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/expansion_tile_component.dart';
import 'package:flutter_application_1/components/files_list_component.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_button_with_icon_children.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:flutter_application_1/hooks/dialog_loader.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_monitoreo_interface.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class GmaoMaintenanceOrderForm extends StatefulWidget {
  final int id;
  const GmaoMaintenanceOrderForm({super.key, required this.id});

  @override
  State<GmaoMaintenanceOrderForm> createState() =>
      _GmaoMaintenanceOrderFormState();
}

class _GmaoMaintenanceOrderFormState extends State<GmaoMaintenanceOrderForm> {
  // // /api/v1/gmao/order2/213
  int? idAssetInidivual;

  int? valuePriority;
  List<DropdownMenuItem> priority = [];

  int? valueState;
  List<DropdownMenuItem> state = [];
  int? valueReplacement;
  List<Map> replacement = [];

  List<Map> comments = [];
  List<Map> files = [];
  List<Map> taskss = [];
  List<Map> taskToBackend = [];
  List staffsRaw = [];
  GlobalKey<FormState> keyForm = GlobalKey();

  TextEditingController assetIndividual = TextEditingController();
  TextEditingController location = TextEditingController();
  TextEditingController typeAsset = TextEditingController();
  TextEditingController requestPerson = TextEditingController();
  TextEditingController level = TextEditingController();
  TextEditingController dateRequest = TextEditingController();
  TextEditingController hoursEstimated = TextEditingController();
  TextEditingController minutesEstimated = TextEditingController();
  // TextEditingController replacement = TextEditingController();
  TextEditingController description = TextEditingController();
  TextEditingController notes = TextEditingController();
  GmaoMonitoreoInterface? monitoreoInterface;
  DateTime? pauseTime;
  int hs = 0;
  Timer? timer;
  Map formRaw = {};
  int? idAssetGeneral;

  int? valueStaff;
  List<DropdownMenuItem> staffs = [];

  int? valueType;
  List<DropdownMenuItem> type = [];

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
    final httpGets = [
      handleGetPriority(),
      handleGetStatus(),
      handleGetStaff(),
      handleGetComments(),
      handleGetReplacement(),
      handleGetype()
    ];
    await Future.wait(httpGets);

    await handleRegister();
    if (mounted) {
      closeDialog(context);
    }
  }

  // api/v1/gmao/status/list
  Future<void> handleGetStatus() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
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
      if (mounted) {
        setState(() {
          state = listRaw;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Future<void> handleGetComments() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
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
      if (mounted) {
        setState(() {
          comments = listRaw;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Future<void> handleGetype() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/maintenance/list2',
      );
      final register = response['data'];
      final List<DropdownMenuItem> listRaw = [];
      for (var element in register) {
        listRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name_maintenancetype'],
            // ignore: use_build_context_synchronously
            colorString: Theme.of(context).colorScheme.onSurface,
          ),
        ));
      }
      setState(() {
        type = listRaw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleFiles(Map register) {
    if (mounted) {
      setState(() {
        files = [];
      });
    }

    final List filesRaw = register['file'] != null && register['file'] != ''
        ? jsonDecode(register['file'])
        : [];

    for (var element in filesRaw) {
      if (mounted) {
        setState(() {
          files.add(element);
        });
      }
    }
  }

  handleRegister() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/order2/${widget.id}',
      );
      final register = response['data'];
      final List replacementRaw = register['order_spare_parts'] ?? [];
      if (register['monitor'] is Map) {
        setState(() {
          monitoreoInterface =
              GmaoMonitoreoInterface.fromJson(register['monitor']);
        });
      }
      for (var element in replacementRaw) {
        final int replacem = replacement.indexWhere(
            (elementx) => elementx['id'] == element?["spare_part"]?['id']);
        if (replacem > 0 && mounted) {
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
      List<Map> normalize = [];
      if (register?['tasks'] != null) {
        for (var element in register?['tasks']) {
          normalize.add({
            'gp_id': element['id'],
            '#type_id': element['maintenance_task_type']['id'],
            'Tipo': element['maintenance_task_type']['name'],
            'Realizada':
                element['execute'] != null && element['execute'] == true
                    ? 'Sí'
                    : 'No',
            'Tarea': element['description_task'],
            '#Procedimientos': element['task_procedures'],
            '#register_backend': element
          });
        }
      }
      if (mounted) {
        setState(() {
          idAssetInidivual = register?['individual']?['id'];
          assetIndividual.text =
              register?['individual']?['asset']?['name_asset'] ?? '';
          idAssetGeneral = register?['individual']?['asset']?['id'];
          // ASSET INDIVIDUAL
          valueStaff = register?['executor']?['staff_id'] ?? null;
          formRaw = register;
          requestPerson.text = register?['staff']?['fullname'] ?? '';
          valuePriority = register?['priority_id'] ?? null;
          valueState = register?['status_id'] ?? null;
          valueType = register['maintenance_type_id'];
          level.text = register?['severity']?['name'] ?? '';
          dateRequest.text = register?['start_date'] ?? '';
          description.text = register?['description_order'] ?? '';
          pauseTime = DateTime.tryParse(register['date_pause_time']);
          hs = int.tryParse(register['hs']) ?? 0;
          taskss = normalize;
          hoursEstimated.text = register['estimated_time'] == null
              ? ''
              : register['estimated_time'].toString().split(':').first;
          '';
          minutesEstimated.text = register['estimated_time'] == null
              ? ''
              : register['estimated_time'].toString().split(':').last;
          taskToBackend = normalize.map(
            (e) {
              final Map registeBack = e['#register_backend'];
              return {
                ...registeBack,
                ...{'execute': e['#select']}
              };
            },
          ).toList();
        });
      }
      if (idAssetInidivual is int) {
        await handleLocation();
        await handleTypeAsset();
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleTypeAsset() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/asset2/individual/$idAssetInidivual',
      );
      final register = response['data'];
      if (mounted) {
        setState(() {
          typeAsset.text = register;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleSendComment(String message) async {
    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postDio(
          context: context,
          // loader: false,
          urlPath: 'api/v1/gmao/message/create',
          jsonData:
              FormData.fromMap({'order_id': widget.id, 'message': message}));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Comentario añadido correctamente'));
      }
      await handleGetComments();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleLocation() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/individual/location/$idAssetInidivual',
      );
      final register = response['data'];
      if (mounted) {
        setState(() {
          location.text = register;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleUpDoc(File file) async {
    try {
      final formData = FormData();
      // formData.('_method', 'put');
      final FormData formDataFull =
          await multipleFiles(images: [file], formData: formData);
      if (mounted) {
        await GetHttpClientCustom().postDio(
            context: context,
            urlPath: 'api/v1/gmao/order2/docs/${widget.id}',
            jsonData: formDataFull);
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Documento adjuntado'));
      }
      handleRegister();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Future<void> handleGetPriority() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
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
            colorString: Theme.of(context).colorScheme.primary,
          ),
        ));
      }
      if (mounted) {
        setState(() {
          priority = listPriorityRaw;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Future<void> handleGetReplacement() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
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
      if (mounted) {
        setState(() {
          replacement = listRaw;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  updateTaskss(List<Map<dynamic, dynamic>> newtaskss) {
    if (mounted) {
      setState(() {
        taskss = newtaskss;
      });
    }
  }

  List<Widget> showTask(List element) {
    return element.map((el) {
      return TextSingleComponent(
          colorString: Theme.of(context).colorScheme.onSecondary,
          textContent: '- ${el['procedure']['description']}');
    }).toList();
  }

  handleCheckJobTime() async {
    try {
      // ignore: use_build_context_synchronously

      await GetHttpClientCustom().postDio(
        context: context,
        jsonData: FormData.fromMap({
          'executor_staff_inner_id': valueStaff,
          'estimated_time': '${hoursEstimated.text}:${minutesEstimated.text}',
          'start_date': dateRequest.text
        }),
        urlPath: 'api/v1/gmao/order2/time?uid=gmao_special_orders',
      );
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          minutesEstimated.text = '0';
          hoursEstimated.text = '0';
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  List<Widget> tasks() {
    List<Widget> tasksToDo = [];
    if (taskss.isNotEmpty) {
      for (var element in taskss) {
        tasksToDo.add(Padding(
          padding: const EdgeInsets.all(8.0),
          child: ItemMesDataTable(
              setState: setState,
              element: element,
              listCard: taskss,
              // select: true,
              // selectHandler: (List<Map<dynamic, dynamic>> a) {
              //   // setState(() {
              //   //   taskToBackend = a.map((e) {
              //   //     final Map registeBack = e['#register_backend'];
              //   //     return {
              //   //       ...registeBack,
              //   //       ...{'execute': e['#select']}
              //   //     };
              //   //   }).toList();
              //   // });
              // },
              rowRaw: [
                ...listFlex(
                    keys: element.keys.toList(),
                    values: element.values.toList(),
                    longString: 100,
                    context: context),
                Flex(
                  direction: Axis.vertical,
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitleComponent(
                      size: 16,
                      textContent: 'Procedimientos:',
                      colorString: Theme.of(context).colorScheme.surface,
                    ),
                    element['#Procedimientos'] is List
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: showTask(element['#Procedimientos']))
                        : const SizedBox.shrink()
                  ],
                )
              ]),
        ));
      }
    }

    // ItemMesDataTable(setState: setState, element: element, listCard: listCard, rowRaw: rowRaw)
    return tasksToDo;
  }

  Widget btnPendienteFaltaRecambio() {
    return ButtonElevatorComponent(
      onPressed: () async {
        final DateTime currentTime = DateTime.timestamp();
        try {
          // ignore: use_build_context_synchronously
          await GetHttpClientCustom().postDio(
              context: context,
              urlPath: 'api/v1/gmao/order2/${widget.id}',
              jsonData: FormData.fromMap({
                'date_pause_time': currentTime.toString(),
                'tasks': jsonEncode(taskToBackend),
                '_method': 'PUT',
                'status_id': 14,
                'hs': hs,
              }));
          if (mounted) {
            snackBarFinalSucessFull(context: context, e: 'Orden actualizada');
            Navigator.pop(context);
            Navigator.pop(context);
          }
        } on DioException catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(snackBarFinalError(errorMessage(e)));
          }
        }
      },
      child: 'Pendiente por falta de recambios',
      colorBg: Theme.of(context).colorScheme.onSurface,
      colorString: Theme.of(context).colorScheme.surface,
    );
  }

  Widget btnAnular() {
    return ButtonElevatorComponent(
      onPressed: () async {
        Navigator.pop(context);
        // try {
        //   // ignore: use_build_context_synchronously
        //   await GetHttpClientCustom().postDio(
        //       context: context,
        //       urlPath: 'api/v1/gmao/order2/${widget.id}',
        //       jsonData: FormData.fromMap({
        //         'date_pause_time': '0000-00-00 00:00:00',
        //         'date_end_time': '0000-00-00 00:00:00',
        //         'end_date': '',
        //         '_method': 'PUT',
        //         'status_id': 13,
        //       }));
        //   if (mounted) {
        //     snackBarFinalSucessFull(context: context, e: 'Orden anulada');
        //     Navigator.pop(context);
        //     Navigator.pop(context);
        //   }
        // } on DioException catch (e) {
        //   if (mounted) {
        //     ScaffoldMessenger.of(context)
        //         .showSnackBar(snackBarFinalError(errorMessage(e)));
        //   }
        // }
        handleSend() async {
          try {
            // ignore: use_build_context_synchronously
            await GetHttpClientCustom().postDio(
                context: context,
                // loader: false,
                urlPath: 'api/v1/gmao/order2/${widget.id}',
                jsonData: FormData.fromMap({
                  'date_pause_time': '0000-00-00 00:00:00',
                  'date_end_time': '0000-00-00 00:00:00',
                  'end_date': '',
                  '_method': 'PUT',
                  'comments': notes.text,
                  'status_id': 13,
                }));
            if (mounted) {
              snackBarFinalSucessFull(context: context, e: 'Orden anulada');

              Navigator.pop(context);
              Navigator.pop(context);
            }
          } on DioException catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(snackBarFinalError(errorMessage(e)));
            }
          }
        }

        showDialog(
            context: context,
            builder: (context) {
              return AlertDialog(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFieldComponent(
                      label: 'Notas',
                      controller: notes,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Column(
                        // mainAxisAlignment:
                        //     MainAxisAlignment.spaceBetween,
                        children: [
                          ButtonElevatorComponent(
                              colorBg: Theme.of(context).colorScheme.onSurface,
                              colorString:
                                  Theme.of(context).colorScheme.surface,
                              onPressed: () {
                                closeDialog(context);
                              },
                              child: 'Cancelar'),
                          ButtonElevatorComponent(
                              colorBg: Theme.of(context).colorScheme.error,
                              colorString:
                                  Theme.of(context).colorScheme.onSecondary,
                              onPressed: handleSend,
                              child: 'Anular'),
                        ],
                      ),
                    )
                  ],
                ),
              );
            });
      },
      child: 'Anular',
      colorBg: Theme.of(context).colorScheme.error,
      colorString: Theme.of(context).colorScheme.surface,
    );
  }

  Widget btnReabrir() {
    return ButtonElevatorComponent(
      onPressed: () async {
        if (keyForm.currentState?.validate() == true) {
          try {
            // ignore: use_build_context_synchronously
            await GetHttpClientCustom().postDio(
                context: context,
                urlPath:
                    'api/v1/gmao/order2/${widget.id}?uid=gmao_maintenance_orders',
                jsonData: FormData.fromMap({
                  'type_assigned': 0,
                  'executor_staff_inner_id': valueStaff,
                  'status_id': 6,
                  'comments': '',
                  '_method': 'PUT',
                }));
            if (mounted) {
              snackBarFinalSucessFull(context: context, e: 'Orden actualizada');
              Navigator.pop(context);
              Navigator.pop(context);
            }
          } on DioException catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(snackBarFinalError(errorMessage(e)));
            }
          }
        }
      },
      child: 'Reabrir',
      colorBg: Theme.of(context).colorScheme.primary,
      colorString: Theme.of(context).colorScheme.surface,
    );
  }

  Widget btnActualizar() {
    return ButtonElevatorComponent(
      onPressed: () async {
        if (keyForm.currentState?.validate() == true) {
          try {
            // ignore: use_build_context_synchronously
            await GetHttpClientCustom().postDio(
                context: context,
                urlPath:
                    'api/v1/gmao/order2/${widget.id}?uid=gmao_maintenance_orders',
                jsonData: FormData.fromMap({
                  ...formRaw,
                  ...{
                    'type_assigned': 0,
                    'executor_staff_inner_id': valueStaff,
                    'priority_id': valuePriority,
                    'start_date': dateRequest.text,
                    'maintenance_type_id': valueType,
                    'description_order': description.text,
                    'estimated_time':
                        '${hoursEstimated.text}:${minutesEstimated.text}',
                    'estimated_hour': hoursEstimated.text,
                    'estimated_min': minutesEstimated.text,
                    'tasks': jsonEncode(formRaw['tasks']),
                    '_method': 'PUT',
                  }
                }));
            if (mounted) {
              snackBarFinalSucessFull(context: context, e: 'Orden actualizada');
              Navigator.pop(context);
              Navigator.pop(context);
            }
            // print(
            //     '${valueStaff} ${hoursEstimated.text} ${minutesEstimated.text}  $valuePriority ${dateRequest.text} ${notes.text} $formRaw');
          } on DioException catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(snackBarFinalError(errorMessage(e)));
            }
          }
        }
      },
      child: 'Actualizar',
      colorBg: Theme.of(context).colorScheme.primary,
      colorString: Theme.of(context).colorScheme.surface,
    );
  }

  List<Widget> switchBtnsSetting() {
    switch (valueState) {
      case 10:
        return [btnPendienteFaltaRecambio(), btnAnular(), btnActualizar()];
      case 11:
        return [btnPendienteFaltaRecambio(), btnAnular(), btnActualizar()];
      case 8:
        return [btnActualizar()];
      case 9:
        return [btnReabrir()];
      case 14:
        return [btnReabrir()];
      default:
        return [];
    }
  }

  showDialogSetting() async {
    return await showDialogComponent(context,
        title: const TitleComponent(
          textContent: 'Acciones',
          size: 16,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: switchBtnsSetting(),
        ));
  }

  Future handleGetStaff() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/personal/staff/gmaoTec',
      );
      final register = response['data'];
      final List<DropdownMenuItem> listRaw = [];
      for (var element in register) {
        listRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['fullname'],
            // ignore: use_build_context_synchronously
            colorString: Theme.of(context).colorScheme.onSurface,
          ),
        ));
      }
      setState(() {
        staffsRaw = register;
        staffs = listRaw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: keyForm,
      crossAxisAlignment: CrossAxisAlignment.center,
      listWidgetBaseAppBar: [
        switchBtnsSetting().isEmpty
            ? const SizedBox.shrink()
            : ButtonIconComponent(
                // iconAlignment: IconAlignment.start,
                // textContent: 'Acciones',
                color: Theme.of(context).colorScheme.onSecondary,
                icon: Icons.settings,
                onPressed: showDialogSetting)
      ],
      widgetList: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            children: [
              Flexible(
                child: SelectComponent(
                  validator: Validators().noNullField,
                  value: valueStaff,
                  items: staffs,
                  onChanged: (p0) {
                    setState(() {
                      valueStaff = p0;
                    });
                  },
                  label: 'Personal',
                ),
              ),
              TextButton(
                  child: const Icon(Icons.search),
                  onPressed: () {
                    showDialogComponent(context,
                        title: const TextSingleComponent(textContent: 'Buscar'),
                        content: SizedBox(
                            width: 300,
                            height: 100,
                            child: Column(
                              children: [
                                Autocomplete(
                                  // fieldViewBuilder: (context,
                                  //     textEditingController,
                                  //     focusNode,
                                  //     onFieldSubmitted) {
                                  //   return const TextFieldComponent(
                                  //       label: 'MSGNRL09');
                                  // },
                                  displayStringForOption: (option) {
                                    return option.$2['fullname'];
                                  },
                                  optionsBuilder: (textEditingValue) {
                                    // element['codeCompany'] + '-' + element['asset']['name_asset']
                                    return staffsRaw.where(
                                      (element) {
                                        final String combinedString =
                                            (element['fullname'])
                                                .toString()
                                                .toLowerCase();
                                        // Convertir el texto de búsqueda a minúsculas
                                        final String searchText =
                                            textEditingValue.text.toLowerCase();
                                        return combinedString
                                            .contains(searchText);
                                      },
                                    ).indexed;
                                  },
                                  onSelected: (a) {
                                    setState(() {
                                      valueStaff = a.$2['id'];
                                    });
                                    closeDialog(context);
                                  },
                                )
                              ],
                            )));
                  }),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Flexible(
                  child: TextFieldComponent(
                keyboardType: TextInputType.number,
                label: 'Horas estimadas',
                controller: hoursEstimated,
                enabled: dateRequest.text.isNotEmpty && valueStaff != null
                    ? true
                    : false,
                validator: Validators().noNullField,
                onChanged: (a) {
                  if (hoursEstimated.text.isEmpty ||
                      hoursEstimated.text == '0') {
                  } else {
                    handleCheckJobTime();
                  }
                },
                formattings: [FilteringTextInputFormatter.digitsOnly],
              )),
              Flexible(
                  child: Padding(
                padding: const EdgeInsets.only(left: 6.0),
                child: TextFieldComponent(
                  label: 'Minutos estimados',
                  controller: minutesEstimated,
                  enabled: dateRequest.text.isNotEmpty && valueStaff != null
                      ? true
                      : false,
                  keyboardType: TextInputType.number,
                  onChanged: (a) {
                    if (minutesEstimated.text.isEmpty ||
                        minutesEstimated.text == '0') {
                    } else {
                      handleCheckJobTime();
                    }
                  },
                  formattings: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^(5[0-9]|[0-4][0-9]|[0-9])$')),
                  ],
                  validator: Validators().zeroToFifty,
                ),
              ))
            ],
          ),
        ),
        monitoreoInterface is GmaoMonitoreoInterface
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TextFieldComponent(
                  enabled: false,
                  controller:
                      TextEditingController(text: monitoreoInterface?.name),
                  label: 'Nombre del monitoreo',
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TextFieldComponent(
                    enabled: false,
                    controller: assetIndividual,
                    label: 'MSGNRL09'),
              ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              enabled: false, controller: location, label: 'gp_location'),
        ),
        valueType == 2
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TextFieldComponent(
                  label: 'Tipo de mantenimiento',
                  controller: TextEditingController(text: 'Preventiva'),
                  enabled: false,
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SelectComponent(
                    value: valueType,
                    validator: Validators().noNullField,
                    onChanged: (a) {
                      setState(() {
                        valueType = a;
                      });
                    },
                    items: type,
                    label: 'Tipo de mantenimiento'),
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
                      label: 'Solicitante'),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: SelectComponent(
                      label: 'gp_priority',
                      value: valuePriority,
                      items: priority,
                      onChanged: (a) {
                        setState(() {
                          valuePriority = a;
                        });
                      }),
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
                      enabled: false, controller: level, label: 'gp_level'),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              onTap: () async {
                final DateTime? datePick = await datePickerCustom(context,
                    //     disabledDates: (DateTime day) {
                    //   return day.isAfter(
                    //           DateTime.now().subtract(const Duration(days: 1))) ||
                    //       day.isAtSameMomentAs(DateTime.now());
                    // },
                    initialDate:
                        DateTime.tryParse(dateRequest.text) ?? DateTime.now());
                if (datePick != null) {
                  setState(() {
                    dateRequest.text = datePick.toString().split(' ')[0];
                  });
                }
              },
              controller: dateRequest,
              label: 'Fecha de inicio estimada'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child:
              TextFieldComponent(controller: description, label: 'MSINPUT05'),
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
                    childTitle: TextButtonWithIconChildren(
                      label: 'Tareas',
                      icon: Icons.list_alt,
                      offBorder: true,
                      // width: 300,
                      onClick: taskss.isEmpty ? null : () {},
                    ),
                    children: [...tasks()]),
              ),

              TextButtonWithIcon(
                label: 'Tomar Foto',
                icon: Icons.camera_alt,
                onClick: () async {
                  final File? imageFromCamera = await imageCamera();
                  if (imageFromCamera != null) {
                    handleUpDoc(imageFromCamera);
                  }
                },
              ),
              // TextButtonWithIcon(
              //   label: 'Subir Documento',
              //   icon: Icons.upload_file,
              //   onClick: () {},
              // ),
              // replacement
              //         .where((element) => element['status'] == true)
              //         .toList()
              //         .isEmpty
              //     ? const SizedBox.shrink()
              //     : SelectMultipleComponent(
              //         allItems: replacement
              //             .where((element) => element['status'] == true)
              //             .toList(),
              //         label: 'Recambios'),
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
                    ),
              // ReplacementListComponentGmaoOperations(
              //   id: idAssetGeneral ?? 0,
              //   idOrder: widget.id,
              //   sendComment: handleSendComment,
              //   label: 'Solicitar Recambios',
              //   onChanged: (a) {},
              // ),
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: TextButtonWithIcon(
                  label: 'Solicitudes de recambio',
                  icon: Icons.request_page,
                  onClick: () async {
                    try {
                      // ignore: use_build_context_synchronously
                      final response = await GetHttpClientCustom().getDio(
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
                          await RoutesV2()
                              .gmaoOperationListRequestReplamentPage(
                                  context: context, id: widget.id);
                        }
                      }
                    } on DioException catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(snackBarFinalError(errorMessage(e)));
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
      goBack: true,
      codeTitle: 'Órdenes de Mantenimiento',
    );
  }
}
