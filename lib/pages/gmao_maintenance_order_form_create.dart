import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/button_filled_icon_text_component.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/dialog_toggle_doc.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/select_multiple_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/job_time.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:flutter_application_1/hooks/dialog_loader.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:flutter_application_1/final/error_message.dart';

class GmaoMaintenanceOrderFormCreate extends StatefulWidget {
  const GmaoMaintenanceOrderFormCreate({
    super.key,
  });

  @override
  State<GmaoMaintenanceOrderFormCreate> createState() =>
      _GmaoMaintenanceOrderFormCreateState();
}

List<String> assigment = ['Asignar a mi', 'Especialidad'];

class _GmaoMaintenanceOrderFormCreateState
    extends State<GmaoMaintenanceOrderFormCreate> {
  // // /api/v1/gmao/order2/213
  List assetsAll = [];
  late int idAssetInidivual;

  int? valuePriority;
  List<DropdownMenuItem> priority = [];

  String? valueJobTime;
  List<DropdownMenuItem> jobTimeList = [];

  int valueState = 10;
  List<DropdownMenuItem> state = [];
  int? valueReplacement;
  List<Map> replacement = [];

  List<Map> comments = [];
  List<File> files = [];
  List<Map> taskss = [];

  int? valueAssets;
  List<DropdownMenuItem> assets = [];

  int? valueType;
  List<DropdownMenuItem> type = [];

  int? valueSpecials;
  List<DropdownMenuItem> specials = [];

  int? serveryValue;
  List<DropdownMenuItem> severity = [];

  TextEditingController assetIndividual = TextEditingController();
  TextEditingController location = TextEditingController();
  TextEditingController typeAsset = TextEditingController();
  TextEditingController requestPerson = TextEditingController();
  TextEditingController level = TextEditingController();
  TextEditingController dateRequest = TextEditingController();
  // TextEditingController replacement = TextEditingController();
  TextEditingController notes = TextEditingController();
  TextEditingController description = TextEditingController();
  DateTime? pauseTime;

  String assigmentCurrent = assigment[0];
  String? hs;
  Map formRaw = {};
  int? idAssetGeneral;
  List staffsRaw = [];
  List<DropdownMenuItem> staffs = [];
  int? valueStaff;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  Barcode? result;
  QRViewController? controller;
  TextEditingController hoursEstimated = TextEditingController();
  TextEditingController minutesEstimated = TextEditingController();

  @override
  void reassemble() {
    super.reassemble();
    pauseQR();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // getAssets();
      config();
    });
  }

  @override
  void dispose() {
    // Desregistrar listeners aquí
    super.dispose();
    if (controller != null) {
      controller!.dispose();
    }
  }

  pauseQR() {
    if (Platform.isAndroid) {
      controller!.pauseCamera();
    } else if (Platform.isIOS) {
      controller!.resumeCamera();
    }
  }

  config() async {
    dialogLoader(context);
    handleGetJobTime();
    handleGetPriority();
    handleGetStatus();
    handleGetype();
    handleGetLevel();
    handleGetSpecialtys();
    handleGetAssets();
    handleGetStaff();
    await handleGetReplacement();
    if (mounted) {
      closeDialog(context);
    }
  }

  handleGetStaff() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/personal/staff/list',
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

  handleSendForm() async {
    try {
      final formData = FormData.fromMap({
        'maintenance_type_id': valueType,
        'description_order': description.text,
        'priority_id': valuePriority,
        'severity_level_id': serveryValue,
        'status_id': valueState,
        'executor_staff_inner_id': valueStaff,
        'status_order': 0,
        'type_assigned': 0,
        'start_date': dateRequest.text,
        'estimated_hour': hoursEstimated.text,
        'estimated_min': minutesEstimated.text,
        'estimated_time': '${hoursEstimated.text}:${minutesEstimated.text}',
        'individual_asset_id': valueAssets,
        'speciality_id': valueSpecials,
      });
      // formData.('_method', 'put');
      final FormData formDataFull =
          await multipleFiles(images: files, formData: formData);

      await GetHttpClientCustom().postDio(
        jsonData: formDataFull,
        context: context,
        urlPath: 'api/v1/gmao/order2/create?uid=gmao_maintenance_orders',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Orden generada'));
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  // api/v1/gmao/status/list
  handleGetStatus() async {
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
            colorString: Theme.of(context).colorScheme.onSurface,
          ),
        ));
      }
      setState(() {
        state = listRaw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleGetLevel() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/severity',
      );
      final register = response['data'];
      final List<DropdownMenuItem> listRaw = [];
      for (var element in register) {
        listRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name'],
            // ignore: use_build_context_synchronously
            colorString: Theme.of(context).colorScheme.onSurface,
          ),
        ));
      }
      setState(() {
        severity = listRaw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleGetype() async {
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
        valueType = 8;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleGetAssets() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath:
            'api/v1/gmao/asset2/individualList?mode=asset&paginate=10000&uid=gmao_special_orders&down_at=true',
      );
      final register = response['data']['data'];
      final List<DropdownMenuItem> listRaw = [];
      for (var element in register) {
        listRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent:
                element['codeCompany'] + '-' + element['asset']['name_asset'],
            // ignore: use_build_context_synchronously
            colorString: Theme.of(context).colorScheme.onSurface,
          ),
        ));
      }
      setState(() {
        assetsAll = register;
        assets = listRaw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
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

  handleTypeAsset() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/asset2/individual/$valueAssets',
      );
      final register = response['data'];
      setState(() {
        typeAsset.text = register;
      });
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
        urlPath: 'api/v1/gmao/individual/location/$valueAssets',
      );
      final register = response['data'];
      setState(() {
        location.text = register;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleGetPriority() async {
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
            colorString: Theme.of(context).colorScheme.onSurface,
          ),
        ));
      }
      setState(() {
        priority = listPriorityRaw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleGetSpecialtys() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/personal/speciality/list',
      );
      final register = response['data'];
      final List<DropdownMenuItem> raw = [];
      for (var element in register) {
        raw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name'],
            // ignore: use_build_context_synchronously
            colorString: Theme.of(context).colorScheme.onSurface,
          ),
        ));
      }
      setState(() {
        specials = raw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleGetJobTime() async {
    final List<DropdownMenuItem> raw = [];
    for (var element in jobTime) {
      raw.add(DropdownMenuItem(
        value: element,
        child: TextSingleComponent(
          textContent: element,
          // ignore: use_build_context_synchronously
          colorString: Theme.of(context).colorScheme.onSurface,
        ),
      ));
    }
    setState(() {
      jobTimeList = raw;
    });
  }

  handleGetReplacement() async {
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
      setState(() {
        replacement = listRaw;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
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
          valueJobTime = null;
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
              // selectHandler: (a) {},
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

  handleHoursEstimated(a) {
    // setState(() {
    //   valueJobTime = a;
    // });
    print('${hoursEstimated.text} ${minutesEstimated.text}');
    // if (assigmentCurrent == assigment[0]) {
    //   handleCheckJobTime();
    // }
  }

  void _onQRViewCreated(QRViewController qr, BuildContext context) {
    controller = qr;
    qr.scannedDataStream.listen((scanData) {
      // qr.stopCamera();
      final assetQr = assetsAll.firstWhere(
        (element) => element['codeCompany'] == scanData.code,
        orElse: () => null,
      );
      final findAsset = assetQr == null ? null : assetQr['id'];
      setState(() {
        result = scanData;
        valueAssets = findAsset;
      });
      if (valueAssets == null) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            'Este activo cuenta con un código QR Invalido, Revise o intente nuevamente.'));
      } else {
        handleLocation();
        handleTypeAsset();
      }
      pauseQR();
      closeDialog(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      crossAxisAlignment: CrossAxisAlignment.start,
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
          child: Flex(
            direction: Axis.horizontal,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: TextFieldComponent(
                      controller: dateRequest,
                      enabled: true,
                      validator: Validators().noNullField,
                      onTap: () async {
                        final DateTime? datePick = await datePickerCustom(
                            context, disabledDates: (DateTime day) {
                          return day.isAfter(DateTime.now()
                                  .subtract(const Duration(days: 1))) ||
                              day.isAtSameMomentAs(DateTime.now());
                        }, initialDate: DateTime.now());
                        if (datePick != null) {
                          setState(() {
                            dateRequest.text =
                                datePick.toString().split(' ')[0];
                          });
                        }
                      },
                      label: 'Fecha de inicio estimado'),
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
        assigmentCurrent == assigment[1]
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SelectComponent(
                  value: valueSpecials,
                  validator: Validators().noNullField,
                  items: specials,
                  label: assigment[1],
                  onChanged: (a) {
                    setState(() {
                      valueSpecials = a;
                    });
                  },
                ),
              )
            : const SizedBox.shrink(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Flexible(
                  child: TextFieldComponent(
                keyboardType: TextInputType.number,
                label: 'Horas estimadas',
                enabled: dateRequest.text.isNotEmpty && valueStaff != null
                    ? true
                    : false,
                controller: hoursEstimated,
                validator: Validators().noNullField,
                onChanged: (a) {
                  handleCheckJobTime();
                },
                formattings: [FilteringTextInputFormatter.digitsOnly],
              )),
              Flexible(
                  child: Padding(
                padding: const EdgeInsets.only(left: 6.0),
                child: TextFieldComponent(
                  label: 'Minutos estimados',
                  enabled: dateRequest.text.isNotEmpty && valueStaff != null
                      ? true
                      : false,
                  controller: minutesEstimated,
                  keyboardType: TextInputType.number,
                  onChanged: (a) {
                    handleCheckJobTime();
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
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 16), child: Divider()),
        // Padding(
        //   padding: const EdgeInsets.symmetric(vertical: 6),
        //   child: SelectComponent(
        //     value: valueAssets,
        //     items: assets,
        //     label: 'MSGNRL09',
        //     onChanged: (a) {
        //       setState(() {
        //         valueAssets = a;
        //       });
        //       handleLocation();
        //       handleTypeAsset();
        //     },
        //   ),
        // ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextSingleComponent(textContent: 'Buscar activo por:'),
            Row(
              children: [
                TextButton(
                    child: const Icon(Icons.qr_code),
                    onPressed: () {
                      showDialogComponent(context,
                          content: SizedBox(
                            width: 300,
                            height: 300,
                            child: QRView(
                              key: qrKey,
                              onQRViewCreated: (QRViewController qr) {
                                _onQRViewCreated(qr, context);
                              },
                            ),
                          ));
                    }),
                TextButton(
                    child: const Icon(Icons.search),
                    onPressed: () {
                      showDialogComponent(context,
                          title:
                              const TextSingleComponent(textContent: 'Buscar'),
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
                                      return option.$2['codeCompany'] +
                                          '-' +
                                          option.$2['asset']['name_asset'];
                                    },
                                    optionsBuilder: (textEditingValue) {
                                      // element['codeCompany'] + '-' + element['asset']['name_asset']
                                      return assetsAll.where(
                                        (element) {
                                          final String combinedString =
                                              (element['codeCompany'] +
                                                      '-' +
                                                      element['asset']
                                                          ['name_asset'])
                                                  .toString()
                                                  .toLowerCase();
                                          // Convertir el texto de búsqueda a minúsculas
                                          final String searchText =
                                              textEditingValue.text
                                                  .toLowerCase();
                                          return combinedString
                                              .contains(searchText);
                                        },
                                      ).indexed;
                                    },
                                    onSelected: (a) {
                                      setState(() {
                                        valueAssets = a.$2['id'];
                                      });
                                      handleLocation();
                                      handleTypeAsset();
                                      closeDialog(context);
                                    },
                                  )
                                ],
                              )));
                    }),
              ],
            )
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Flex(direction: Axis.horizontal, children: [
            Expanded(
              child: SelectComponent(
                validator: Validators().noNullField,
                value: valueAssets,
                items: assets,
                label: 'MSGNRL09',
                onChanged: (a) {
                  setState(() {
                    valueAssets = a;
                  });
                  handleLocation();
                  handleTypeAsset();
                },
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              enabled: false, controller: location, label: 'gp_location'),
        ),
        // Padding(
        //   padding: const EdgeInsets.symmetric(vertical: 6),
        //   child: TextFieldComponent(
        //       enabled: false, controller: typeAsset, label: 'MSDRLS12'),
        // ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SelectComponent(
              value: valueType,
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
                  child: SelectComponent(
                    label: 'gp_state',
                    value: valueState,
                    items: state,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: SelectComponent(
                    value: serveryValue,
                    items: severity,
                    label: 'gp_level',
                    onChanged: (a) {
                      setState(() {
                        serveryValue = a;
                      });
                    },
                  ),
                ),
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              validator: Validators().noNullField,
              controller: description,
              label: 'MSINPUT05'),
        ),

        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: TitleComponent(
            textContent: 'Documentos:',
            size: 16,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: files
                .map((e) => ButtonFilledIconTextComponent(
                    styles:
                        ButtonStyle(padding: WidgetStateProperty.resolveWith(
                      (states) {
                        return EdgeInsets.all(16);
                      },
                    )),
                    // color: Theme.of(context).colorScheme.primary,
                    iconAlignment: IconAlignment.start,
                    textContent: routeUser(e),
                    icon: Icons.document_scanner,
                    onPressed: () async {
                      final File? deleting = await showDialogComponent(context,
                          title: const TitleComponent(
                            textContent: 'Opciones',
                            size: 16,
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ButtonFilledIconTextComponent(
                                  iconAlignment: IconAlignment.start,
                                  textContent: 'Eliminar',
                                  icon: Icons.delete,
                                  onPressed: () {
                                    Navigator.pop(context, e);
                                  })
                            ],
                          ));
                      if (deleting != null) {
                        setState(() {
                          files.remove(deleting);
                        });
                      }
                    }))
                .toList(),
          ),
        ),

        Padding(
          padding: const EdgeInsets.only(bottom: 200),
          child: Wrap(
            children: [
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
            ],
          ),
        ),
      ],
      goBack: true,
      codeTitle: 'Órdenes de Mantenimiento',
      listWidgetBaseAppBar: [
        ButtonIconComponent(
            color: Theme.of(context).colorScheme.onSecondary,
            icon: Icons.document_scanner,
            onPressed: () async {
              try {
                final List? img =
                    await popUpChoiceCameraOrGallery(context: context);
                if (img != null && img.first != null && img.isNotEmpty) {
                  setState(() {
                    files = [...files, ...img];
                  });
                }
                // print(files);
              } on DioException catch (e) {
                print(e);
              }
            }),
        ButtonIconComponent(
            color: Theme.of(context).colorScheme.onSecondary,
            icon: Icons.send,
            onPressed: () async {
              if (_formKey.currentState?.validate() == true) {
                handleSendForm();
              }
            }),
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
