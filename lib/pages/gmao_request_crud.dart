import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/final/error_message.dart';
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
import 'package:flutter_application_1/hooks/dialog_loader.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';

class GmaoRequestCrud extends StatefulWidget {
  final int formUpdate;
  final String statusText;
  const GmaoRequestCrud(
      {super.key, required this.formUpdate, required this.statusText});

  @override
  State<GmaoRequestCrud> createState() => _GmaoRequestCrudState();
}

class _GmaoRequestCrudState extends State<GmaoRequestCrud> {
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
  List<Map> filesUrlsG = [];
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

  String? hs;
  Map formRaw = {};
  int? idAssetGeneral;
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

  // api/v1/gmao/main2/737

  handleShow() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: true,
        urlPath: 'api/v1/gmao/main2/${widget.formUpdate}',
      );

      final register = response['data'];
      final List filesUrls =
          register['file'] == null ? [] : jsonDecode(register['file']);
      final List<Map> filesRaw = filesUrls.map((e) {
        final Map a = e;
        return {...a};
      }).toList();
      setState(() {
        formRaw = register;
        valueAssets = register['individual']['id'];
        location.text = register['individual']?['asset']?['name_asset'];
        valueType = register['maintenance_type_id'];
        valuePriority = register['priority_id'];
        serveryValue = register['severity_level_id'];
        description.text = register['description_request'];
        filesUrlsG = filesRaw;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // getAssets();

      initt();
    });
  }

  initt() async {
    await config();
    if (widget.formUpdate != -1) {
      await handleShow();
    }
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
    handleGetAssets();
    handleGetJobTime();
    handleGetPriority();
    handleGetStatus();
    handleGetype();
    handleGetLevel();
    handleGetSpecialtys();
    await handleGetReplacement();
    if (mounted) {
      closeDialog(context);
    }
  }

  handleSendFormUpdate() async {
    try {
      final formData = FormData.fromMap({
        'individual_asset_id': valueAssets,
        'maintenance_type_id': valueType,
        'description_request': description.text,
        'priority_id': valuePriority,
        'severity_level_id': serveryValue,
        '_method': 'PUT'
      });
      // formData.('_method', 'put');
      final FormData formDataFull =
          await multipleFiles(images: files, formData: formData);

      await GetHttpClientCustom().postDio(
        jsonData: formDataFull,
        context: context,
        urlPath: 'api/v1/gmao/main2/${widget.formUpdate}?uid=gmao_requests',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Solicitud actualizada'));
      }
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
        'individual_asset_id': valueAssets,
        'maintenance_type_id': valueType,
        'description_request': description.text,
        'priority_id': valuePriority,
        'severity_level_id': serveryValue
      });
      // formData.('_method', 'put');
      final FormData formDataFull =
          await multipleFiles(images: files, formData: formData);

      await GetHttpClientCustom().postDio(
        jsonData: formDataFull,
        context: context,
        urlPath: 'api/v1/gmao/main2/create?uid=gmao_requests',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Solicitud generada'));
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
        if (widget.formUpdate == -1) {
          valueType = listRaw.any((e) => e.value == 8) ? 8 : null;
        }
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
        widget.formUpdate != -1
            ? Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: TextFieldComponent(
                  label: 'gp_state',
                  enabled: false,
                  controller: TextEditingController(text: widget.statusText),
                ),
              )
            : const SizedBox.shrink(),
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
                child: SelectComponent(
                  value: valuePriority,
                  items: priority,
                  label: 'Prioridad',
                  validator: Validators().noNullField,
                  onChanged: (a) {
                    setState(() {
                      valuePriority = a;
                    });
                  },
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: SelectComponent(
                    value: serveryValue,
                    items: severity,
                    label: 'gp_level',
                    validator: Validators().noNullField,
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
            textContent: 'Documentos (Enviados):',
            size: 16,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: filesUrlsG
                .map((e) => ButtonFilledIconTextComponent(
                    styles:
                        ButtonStyle(padding: WidgetStateProperty.resolveWith(
                      (states) {
                        return EdgeInsets.all(16);
                      },
                    )),
                    // color: Theme.of(context).colorScheme.primary,
                    iconAlignment: IconAlignment.start,
                    textContent: routeUserString(e['name']),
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
                                  textContent: 'Descargar',
                                  icon: Icons.download,
                                  onPressed: () async {
                                    await downloadFile(
                                        url: e['url'], context: context);
                                    Navigator.pop(context);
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
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: TitleComponent(
            textContent: 'Documentos (Sin enviar):',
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
      codeTitle: 'Solicitudes',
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
                widget.formUpdate == -1
                    ? handleSendForm()
                    : handleSendFormUpdate();
              }
            }),
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
