import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/checkbox_component.dart';
import 'package:flutter_application_1/components/comments_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/expansion_tile_component.dart';
import 'package:flutter_application_1/components/files_list_component.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/components/replacement_list_component_gmao_operation.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_button_with_icon_children.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/box_constraints.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/dialog_loader.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/hooks/remame_file.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/interfaces_frontend/general_doc_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_asset_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_monitoreo_interface.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';

class GmaoOperationsEditPage extends StatefulWidget {
  final int id;
  const GmaoOperationsEditPage({super.key, required this.id});

  @override
  State<GmaoOperationsEditPage> createState() => _GmaoOperationsEditPageState();
}

class _GmaoOperationsEditPageState extends State<GmaoOperationsEditPage> {
  // // /api/v1/gmao/order2/213
  int? idAssetInidivual;
  GmaoAssetInterface generalDocInterface =
      GmaoAssetInterface(id: -1, others: {}, docs: [], manuals: []);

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

  TextEditingController assetIndividual = TextEditingController();
  TextEditingController location = TextEditingController();
  TextEditingController typeAsset = TextEditingController();
  TextEditingController requestPerson = TextEditingController();
  TextEditingController level = TextEditingController();
  TextEditingController dateRequest = TextEditingController();
  // TextEditingController replacement = TextEditingController();
  TextEditingController description = TextEditingController();
  TextEditingController notes = TextEditingController();
  DateTime? pauseTime;
  int hs = 0;
  Timer? timer;
  GmaoMonitoreoInterface? monitoreoInterface;
  Map formRaw = {};
  bool makeChecklist = false;
  int? idAssetGeneral;
  bool geoAsset2Enabled = false;
  bool geoBuildingEnabled = false;
  double? latitudeAsset;
  double? longitudeAsset;
  final GlobalKey<FormState> formKeyFinish = GlobalKey<FormState>();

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
    // TODO: implement dispose
    super.dispose();
    detenerTimer();
  }

  bool shouldHideComponent(String componentKey, String subKey) {
    final tenantClientProvider =
        Provider.of<TenantClientProvider>(context, listen: false);
    return tenantClientProvider.hasToHideComponent(componentKey, subKey);
  }

  int? dynamicToInt(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  double? dynamicToDouble(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value.trim().replaceAll(',', '.'));
    }
    return null;
  }

  bool isGeoEntityEnabled(List listRaw, String entityType) {
    for (final dynamic element in listRaw) {
      if (element is Map && element['entity_type'] == entityType) {
        return element['enabled'] == true;
      }
    }
    return false;
  }

  dynamic getPayload(dynamic response) {
    if (response is Map) {
      return response['data'] ?? response;
    }
    return null;
  }

  Map<String, dynamic>? normalizeGeolocation(dynamic response) {
    final payload = getPayload(response);
    final geolocation = payload is Map ? payload['geolocation'] ?? payload : null;
    if (geolocation is! Map) {
      return null;
    }
    final lat = dynamicToDouble(geolocation['latitud']);
    final lng = dynamicToDouble(geolocation['longitud']);
    if (lat == null || lng == null) {
      return null;
    }
    return {
      'latitud': lat,
      'longitud': lng,
    };
  }

  Future<void> handleGetGeolocationConfig() async {
    try {
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/geolocation-config',
      );
      final listRaw = getPayload(response);
      if (listRaw is List && mounted) {
        setState(() {
          geoAsset2Enabled = isGeoEntityEnabled(listRaw, 'gmao_asset2');
          geoBuildingEnabled = isGeoEntityEnabled(listRaw, 'gmao_building');
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          geoAsset2Enabled = false;
          geoBuildingEnabled = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>?> getGeolocationByPath(String urlPath) async {
    try {
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: urlPath,
      );
      return normalizeGeolocation(response);
    } catch (_) {
      return null;
    }
  }

  Future<void> handleLoadGeolocation(Map register) async {
    if (register['monitor'] is Map) {
      if (mounted) {
        setState(() {
          latitudeAsset = null;
          longitudeAsset = null;
        });
      }
      return;
    }

    final int? individualAssetId = dynamicToInt(
      register['individual_asset_id'] ?? register['individual']?['id'],
    );
    if (individualAssetId == null) {
      if (mounted) {
        setState(() {
          latitudeAsset = null;
          longitudeAsset = null;
        });
      }
      return;
    }

    await handleGetGeolocationConfig();
    if (!(geoAsset2Enabled || geoBuildingEnabled)) {
      if (mounted) {
        setState(() {
          latitudeAsset = null;
          longitudeAsset = null;
        });
      }
      return;
    }

    try {
      final infoResponse = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/individual/info/$individualAssetId',
      );
      final info = getPayload(infoResponse);
      if (info is! Map) {
        return;
      }

      final int? asset2Id = dynamicToInt(
          info['asset']?['id'] ?? info['asset2_id'] ?? info['asset_id']);
      final int? buildingId = dynamicToInt(
          info['location']?['building']?['id'] ?? info['building_id']);

      Map<String, dynamic>? geolocation;
      if (geoAsset2Enabled && asset2Id != null) {
        geolocation =
            await getGeolocationByPath('api/v1/gmao/asset2/$asset2Id/geolocation');
      }
      if (geolocation == null && geoBuildingEnabled && buildingId != null) {
        geolocation = await getGeolocationByPath(
            'api/v1/gmao/building/$buildingId/geolocation');
      }

      if (mounted) {
        setState(() {
          latitudeAsset = geolocation?['latitud'];
          longitudeAsset = geolocation?['longitud'];
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          latitudeAsset = null;
          longitudeAsset = null;
        });
      }
    }
  }

  bool canShowGeolocationButton() {
    if (shouldHideComponent('gmao_operations_edit', 'btn_geolocation')) {
      return false;
    }
    if (!(geoAsset2Enabled || geoBuildingEnabled)) {
      return false;
    }
    return latitudeAsset != null && longitudeAsset != null;
  }

  Future<void> openGoogleMaps() async {
    final lat = latitudeAsset;
    final lng = longitudeAsset;
    if (lat == null || lng == null) {
      snackBarFinalErrorFull(
          context: context, e: 'No hay geolocalización válida para esta orden');
      return;
    }
    try {
      final intent = AndroidIntent(
        action: 'action_view',
        package: 'com.google.android.apps.maps',
        data: 'google.navigation:q=$lat,$lng',
      );
      await intent.launch();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
      }
    }
  }

  Future<void> openWaze() async {
    final lat = latitudeAsset;
    final lng = longitudeAsset;
    if (lat == null || lng == null) {
      snackBarFinalErrorFull(
          context: context, e: 'No hay geolocalización válida para esta orden');
      return;
    }
    try {
      final intent = AndroidIntent(
        action: 'action_view',
        package: 'com.waze',
        data: 'waze://?ll=$lat,$lng&navigate=yes',
      );
      await intent.launch();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
      }
    }
  }

  Future<void> openMapPicker() async {
    if (!mounted) {
      return;
    }
    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Abrir navegación'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ButtonElevatorComponent(
                colorString: Theme.of(context).colorScheme.surface,
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await openGoogleMaps();
                },
                child: 'Google Maps',
              ),
              ButtonElevatorComponent(
                colorBg: Theme.of(context).colorScheme.onSurface,
                colorString: Theme.of(context).colorScheme.surface,
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await openWaze();
                },
                child: 'Waze',
              ),
            ],
          ),
        );
      },
    );
  }

  void diferenciaEnSegundos(String fechaString) {
    DateTime fechaActual = DateTime.now();
    DateTime fechaDada =
        DateTime.parse(fechaString); // Convierte la cadena a DateTime

    // Calcula la diferencia en segundos
    int diferencia = fechaActual.difference(fechaDada).inSeconds;

    // Actualiza hs con la diferencia calculada
    hs += diferencia;

    // Inicia el temporizador para incrementar hs cada segundo
    timer?.cancel(); // Cancela cualquier temporizador existente
    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        hs++;
      });
      // print(hs);
    });
  }

  void detenerTimer() {
    timer?.cancel(); // Método para detener el temporizador si es necesario
  }

  handleHs() {
    //     response.date_pause_time &&
    // response.date_pause_time !== '0000-00-00 00:00:00' &&
    // response.status_id === 7
    if (valueState == 7 &&
        formRaw['data']['date_pause_time'] != null &&
        formRaw['data']['date_pause_time'] != '0000-00-00 00:00:00') {
      diferenciaEnSegundos(formRaw['data']['date_pause_time']);
    }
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

  handleGetComments() async {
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

  handleFiles(Map register) {
    if (mounted) {
      setState(() {
        files = [];
      });
    }
    // final filess = register['file'];
    final List filesRaw = register['file'] != null && register['file'] != ''
        ? jsonDecode(register['file'])
        : [];

    // print(filess);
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
      await handleLoadGeolocation(register);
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
            'Tarea': element['description_task'],
            '#select': element['execute'] ?? false,
            '#Procedimientos': element['task_procedures'],
            '#register_backend': element
          });
        }
      }
      if (monitoreoInterface == null) {
        final asset01 = register['individual']['asset'];
        final List<GeneralDocInterface> docs =
            asset01?['documents'] is String &&
                    asset01['documents'].toString().contains('url')
                ? List.generate(
                    jsonDecode(asset01['documents']).length,
                    (index) {
                      final actual =
                          jsonDecode(asset01['documents']).elementAt(index);
                      return GeneralDocInterface(
                          name: actual['name'], url: actual['url']);
                    },
                  )
                : [];

        final List<GeneralDocInterface> manuals = asset01?['manual']
                    is String &&
                asset01['manual'].toString().contains('url')
            ? List.generate(
                jsonDecode(asset01['manual']).length,
                (index) {
                  final actual = jsonDecode(asset01['manual']).elementAt(index);
                  return GeneralDocInterface(
                      name: actual['name'], url: actual['url']);
                },
              )
            : [];
        setState(() {
          idAssetInidivual = register['individual']['id'];
          assetIndividual.text = register['individual']['asset']['name_asset'];
          idAssetGeneral = register['individual']['asset']['id'];
          generalDocInterface = GmaoAssetInterface(
              id: asset01['id'],
              others: asset01,
              docs: docs,
              manuals: manuals,
              photo: asset01['photo']);
        });
      }

      if (mounted) {
        setState(() {
          formRaw = response;

          requestPerson.text = register?['staff']?['fullname'] ?? '';
          valuePriority = register?['priority_id'];
          valueState = register?['status_id'];
          level.text = register?['severity']?['name'] ?? '';
          dateRequest.text = register?['start_date'] ?? '';
          description.text = register?['description_order'] ?? '';
          pauseTime = DateTime.tryParse(register['date_pause_time']);
          hs = int.tryParse(register['hs']) ?? 0;

          taskss = normalize;
          taskToBackend = normalize.map(
            (e) {
              final Map registeBack = e['#register_backend'];
              return {
                ...registeBack,
                ...{'execute': e['#select']}
              };
            },
          ).toList();

          // valueReplacement?.addAll(listRaw);
          // status = register?['status_id']?['name'] ?? '';
          // assetIndividual.text = register['individual']['asset']['name_asset'];
        });
      }
      handleHs();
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
    final docRenamed = renameFileGeneral(file);
    try {
      final formData = FormData();
      // formData.('_method', 'put');
      final FormData formDataFull =
          await multipleFiles(images: [docRenamed], formData: formData);
      if (mounted) {
        await GetHttpClientCustom().postDio(
            context: context,
            urlPath: 'api/v1/gmao/order2/docs/${widget.id}',
            jsonData: formDataFull);
        // ignore: use_build_context_synchronously
        // ScaffoldMessenger.of(context)
        //     .showSnackBar(snackBarFinalSuccessful('Documento adjuntado'));
      }
      handleRegister();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Widget btnContinuar({VoidCallback? onAfterPressed}) {
    return ButtonElevatorComponent(
        colorString: Theme.of(context).colorScheme.surface,
        onPressed: () async {
          final DateTime currentTime = DateTime.timestamp();
          try {
            // ignore: use_build_context_synchronously
            await GetHttpClientCustom().postDio(
                context: context,
                urlPath: 'api/v1/gmao/order2/${widget.id}',
                jsonData: FormData.fromMap({
                  'date_pause_time': currentTime.toString(),
                  'status_id': 7,
                  '_method': 'PUT',
                  'tasks': jsonEncode(taskToBackend),
                  'hs': hs,
                }));
            if (mounted) {
              detenerTimer();
              handleRegister();
              onAfterPressed?.call();
            }
          } on DioException catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(snackBarFinalError(e.message ?? ''));
            }
          }
        },
        child: 'Continuar');
  }

  Widget btnFinDeJornada({VoidCallback? onAfterPressed}) {
    if (shouldHideComponent('gmao_operations_edit', 'btn_fin_de_jornada')) {
      return SizedBox.shrink();
    }
    return ButtonElevatorComponent(
        colorBg: Theme.of(context).colorScheme.onSurface,
        colorString: Theme.of(context).colorScheme.surface,
        onPressed: () async {
          final DateTime currentTime = DateTime.timestamp();
          try {
            // ignore: use_build_context_synchronously
            await GetHttpClientCustom().postDio(
                context: context,
                urlPath: 'api/v1/gmao/order2/${widget.id}',
                jsonData: FormData.fromMap({
                  'date_pause_time': currentTime.toString(),
                  'status_id': 11,
                  '_method': 'PUT',
                  'tasks': jsonEncode(taskToBackend),
                  'hs': hs,
                }));
            if (mounted) {
              detenerTimer();
              onAfterPressed?.call();
              Navigator.pop(context, true);
            }
          } on DioException catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(snackBarFinalError(errorMessage(e)));
            }
          }
        },
        child: 'Fin de jornada');
  }

  Widget btnPausar({VoidCallback? onAfterPressed}) {
    // ok
    return ButtonElevatorComponent(
      onPressed: () async {
        final DateTime currentTime = DateTime.timestamp();
        try {
          // ignore: use_build_context_synchronously
          await GetHttpClientCustom().postDio(
              context: context,
              // loader: false,
              urlPath: 'api/v1/gmao/order2/${widget.id}',
              jsonData: FormData.fromMap({
                'date_pause_time': currentTime.toString(),
                'status_id': 6,
                'hs': hs,
                'tasks': jsonEncode(taskToBackend),
                '_method': 'PUT'
              }));
          detenerTimer();
          await handleRegister();
          if (mounted) onAfterPressed?.call();
        } on DioException catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(snackBarFinalError(errorMessage(e)));
          }
        }
      },
      child: 'Pausar',
      colorString: Theme.of(context).colorScheme.surface,
    );
  }

  Widget btnFaltaRecambio({VoidCallback? onAfterPressed}) {
    if (shouldHideComponent(
        'gmao_operations_edit', 'btn_no_work_by_recambios')) {
      return SizedBox.shrink();
    }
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
            detenerTimer();
            onAfterPressed?.call();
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

  redirectMonitoreo() async {
    return await RoutesV2().gmaoMonitoreoShow(
        context: context,
        idOrder: widget.id,
        gmaoMonitoreoInterface: monitoreoInterface!,
        handleSend: handleSendFinalizarNoRegister);
  }

  Widget btnReanudar({VoidCallback? onAfterPressed}) {
    return ButtonElevatorComponent(
      onPressed: () async {
        final DateTime currentTime = DateTime.timestamp();
        try {
          // ignore: use_build_context_synchronously
          await GetHttpClientCustom().postDio(
              context: context,
              urlPath: 'api/v1/gmao/order2/${widget.id}',
              jsonData: FormData.fromMap(
                {
                  'date_pause_time': currentTime.toString(),
                  'tasks': jsonEncode(taskToBackend),
                  'status_id': 7,
                  'hs': hs,
                  '_method': 'PUT'
                },
              ));
          if (monitoreoInterface is GmaoMonitoreoInterface) {
            await handleRegister();
            await redirectMonitoreo();
          } else {
            handleRegister();
          }
          if (mounted) onAfterPressed?.call();
        } on DioException catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(snackBarFinalError(errorMessage(e)));
          }
        }
      },
      child: 'Reanudar',
      colorString: Theme.of(context).colorScheme.surface,
    );
  }

  handleSendFinalizarTenant() {
    final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
    final tenancy = user.justTenant.toString().toLowerCase();

    switch (tenancy) {
      case 'europastry':
        if (formKeyFinish.currentState?.validate() == true) {
          handleSendFinalizar();
        }
      default:
        return handleSendFinalizar();
    }
  }

  handleSendFinalizar() async {
    final DateTime currentTime = DateTime.timestamp();
    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postDio(
          context: context,
          // loader: false,
          urlPath: 'api/v1/gmao/order2/${widget.id}',
          jsonData: FormData.fromMap({
            'date_pause_time': currentTime.toString(),
            'date_end_time': currentTime.toString(),
            'make_checklist': makeChecklist,
            'status_id': 4,
            'comments': notes.text,
            'tasks': jsonEncode(taskToBackend),
            '_method': 'PUT',
            'hs': hs
          }));
      if (mounted) {
        closeDialog(context);
      }
      await handleRegister();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleSendFinalizarNoRegister(String comment) async {
    final DateTime currentTime = DateTime.timestamp();
    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postDio(
          context: context,
          // loader: false,
          urlPath: 'api/v1/gmao/order2/${widget.id}',
          jsonData: FormData.fromMap({
            'date_pause_time': currentTime.toString(),
            'date_end_time': currentTime.toString(),
            'status_id': 4,
            'comments': comment,
            'tasks': jsonEncode(taskToBackend),
            '_method': 'PUT',
            'hs': hs
          }));
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Widget btnFinalizado({VoidCallback? onAfterPressed}) {
    return ButtonElevatorComponent(
      onPressed: () async {
        final mandatoryTaskDone = taskss.where(
          (element) {
            return element['#type_id'] == 1 && element['#select'] == false;
          },
        );
        // print(.isEmpty);
        if (mandatoryTaskDone.isNotEmpty) {
          snackBarFinalErrorFull(
              context: context,
              e: 'Todas las tareas Obligatorias deben realizarse y ser marcadas');
        } else {
          onAfterPressed?.call();
          showDialog(
              context: context,
              builder: (context) {
                return StatefulBuilder(builder: (context, setState) {
                  return AlertDialog(
                    content: Form(
                      key: formKeyFinish,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          monitoreoInterface is GmaoMonitoreoInterface
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8.0),
                                  child: !shouldHideComponent(
                                          'gmao_operations_edit',
                                          'checklist_de_calidad')
                                      ? Row(
                                          children: [
                                            Flexible(
                                              child: CheckboxComponent(
                                                  onChanged: (a) {
                                                    setState(() {
                                                      makeChecklist =
                                                          !makeChecklist;
                                                    });
                                                  },
                                                  value: makeChecklist),
                                            ),
                                            Flexible(
                                              child: TextSingleComponent(
                                                  fontWeight: FontWeight.bold,
                                                  textContent:
                                                      'Hacer checklist de calidad'),
                                            )
                                          ],
                                        )
                                      : SizedBox.shrink(),
                                ),
                          TextFieldComponent(
                            label: 'Notas',
                            controller: notes,
                            validator: Validators().noNullField,
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Column(
                              // mainAxisAlignment:
                              //     MainAxisAlignment.spaceBetween,
                              children: [
                                ButtonElevatorComponent(
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                    onPressed: handleSendFinalizarTenant,
                                    child: 'Enviar'),
                                ButtonElevatorComponent(
                                    colorBg:
                                        Theme.of(context).colorScheme.onSurface,
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                    onPressed: () {
                                      closeDialog(context);
                                    },
                                    child: 'Cancelar'),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
                  );
                });
              });
        }
      },
      colorString: Theme.of(context).colorScheme.surface,
      child: 'Finalizado',
    );
  }

  hideDialogEpisRequiredIniciar() {
    return monitoreoInterface is GmaoMonitoreoInterface;
  }

  initTimerOrder() async {
    final DateTime currentTime = DateTime.timestamp();
    return await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/gmao/order2/${widget.id}',
        jsonData: FormData.fromMap({
          'date_start_time': currentTime.toString(),
          'tasks': jsonEncode(taskToBackend),
          'date_pause_time': currentTime.toString(),
          'status_id': 7,
          'hs': '0',
          '_method': 'PUT'
        }));
  }

  Widget btnIniciar({VoidCallback? onAfterPressed}) {
    return ButtonElevatorComponent(
        onPressed: () async {
          if (hideDialogEpisRequiredIniciar()) {
            await initTimerOrder();
            await handleRegister();
            redirectMonitoreo();
            if (mounted) onAfterPressed?.call();
            return;
          } else {
            onAfterPressed?.call();
            final Map? ab = await showDialog(
              context: context,
              builder: (context) {
                return AlertDialog(
                  content: Container(
                    constraints: box,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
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
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            // mainAxisAlignment:
                            //     MainAxisAlignment.spaceBetween,
                            children: [
                              ButtonElevatorComponent(
                                  colorBg:
                                      Theme.of(context).colorScheme.onSurface,
                                  colorString:
                                      Theme.of(context).colorScheme.surface,
                                  onPressed: () {
                                    closeDialog(context);
                                  },
                                  child: 'Cancelar'),
                              ButtonElevatorComponent(
                                  colorBg:
                                      Theme.of(context).colorScheme.onSurface,
                                  colorString:
                                      Theme.of(context).colorScheme.surface,
                                  onPressed: () async {
                                    try {
                                      // ignore: use_build_context_synchronously
                                      await GetHttpClientCustom().postDio(
                                          // loader: true,
                                          context: context,
                                          urlPath: 'api/v1/gmao/order2/epis',
                                          jsonData: FormData.fromMap({
                                            'epis_approved': 0,
                                            'id': widget.id,
                                          }));
                                      if (mounted) {
                                        Navigator.pop(
                                            context, {'episCancel': true});
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                e is DioException
                                                    ? errorMessage(e)
                                                    : e.toString()));
                                      }
                                    }
                                  },
                                  child: 'Rechazar'),
                              ButtonElevatorComponent(
                                  colorString:
                                      Theme.of(context).colorScheme.surface,
                                  onPressed: () async {
                                    try {
                                      // ignore: use_build_context_synchronously
                                      await GetHttpClientCustom().postDio(
                                          loader: false,
                                          context: context,
                                          urlPath: 'api/v1/gmao/order2/epis',
                                          jsonData: FormData.fromMap({
                                            'epis_approved': 1,
                                            'id': widget.id,
                                          }));
                                      await initTimerOrder();
                                      if (mounted) {
                                        closeDialog(context);
                                        handleRegister();
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                e is DioException
                                                    ? errorMessage(e)
                                                    : e.toString()));
                                      }
                                    }
                                  },
                                  child: 'Aceptar')
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                );
              },
            );
            if (ab is Map && mounted) {
              Navigator.pop(context, true);
            }
          }
        },
        colorString: Theme.of(context).colorScheme.surface,
        child: 'Iniciar');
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
            colorString: Theme.of(context).colorScheme.outline,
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
              select: valueState == 10 ? null : true,
              selectHandler: (List<Map<dynamic, dynamic>> a) {
                setState(() {
                  taskToBackend = a.map((e) {
                    final Map registeBack = e['#register_backend'];
                    return {
                      ...registeBack,
                      ...{'execute': e['#select']}
                    };
                  }).toList();
                });
              },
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
        case 8:
        case 1:
          return SizedBox(
              width: MediaQuery.of(context).size.width, child: btnIniciar());
        default:
          return Column(
            children: [
              isPause ? btnReanudar() : const SizedBox.shrink(),
              isExecutting ? btnPausar() : const SizedBox.shrink(),
              valueState == 14 || monitoreoInterface is GmaoMonitoreoInterface
                  ? const SizedBox.shrink()
                  : btnFinalizado(),
            ],
          );
      }
    }
  }

  boolColor(bool bolean) {
    return bolean
        ? Theme.of(context).colorScheme.outline
        : Theme.of(context).colorScheme.primary;
  }

  showBtnMonitoreo() {
    return monitoreoInterface is GmaoMonitoreoInterface && (valueState == 7);
  }

  List<Widget> buildAccionesOrdenSheetChildren(BuildContext sheetContext) {
    if (valueState == null) return [];
    if (valueState == 5 ||
        valueState == 3 ||
        valueState == 9 ||
        valueState == 12 ||
        valueState == 13 ||
        valueState == 15) {
      return [];
    }
    void closeSheet() => Navigator.pop(sheetContext);
    final List<Widget> children = [];

    if (valueState != 14 && monitoreoInterface is! GmaoMonitoreoInterface) {
      children.add(btnFaltaRecambio(onAfterPressed: closeSheet));
    }

    if (valueState == 10 || valueState == 8 || valueState == 1) {
      children.add(btnIniciar(onAfterPressed: closeSheet));
    } else {
      final isPause = valueState == 6;
      final isExecutting = valueState == 7;
      if (isPause) children.add(btnReanudar(onAfterPressed: closeSheet));
      if (isExecutting) children.add(btnPausar(onAfterPressed: closeSheet));
      if (valueState != 14 && monitoreoInterface is! GmaoMonitoreoInterface) {
        children.add(btnFinalizado(onAfterPressed: closeSheet));
      }
    }

    if (valueState != 11 &&
        valueState != 14 &&
        valueState != 8 &&
        valueState != 10 &&
        valueState != 1) {
      children.add(btnFinDeJornada(onAfterPressed: closeSheet));
    }
    if (valueState == 11 || valueState == 14) {
      children.add(btnContinuar(onAfterPressed: closeSheet));
    }

    return children;
  }

  void openAccionesOrdenBottomSheet() {
    if (valueState == 4 || valueState == null) return;
    final hasActions = buildAccionesOrdenSheetChildren(context).isNotEmpty;
    if (!hasActions) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        final list = buildAccionesOrdenSheetChildren(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                TitleComponent(
                  textContent: 'Acciones de orden',
                  size: 18,
                  colorString: Theme.of(context).colorScheme.onSurface,
                ),
                const SizedBox(height: 16),
                ...list.map((w) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: w,
                    )),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
        crossAxisAlignment: CrossAxisAlignment.center,
        widgetList: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              showBtnMonitoreo()
                  ? ButtonIconComponent(
                      color: Theme.of(context).colorScheme.primary,
                      icon: Icons.note_alt,
                      onPressed: redirectMonitoreo,
                    )
                  : const SizedBox(),
              ButtonIconComponent(
                  color: boolColor(generalDocInterface.photo == null ||
                      generalDocInterface.photo!.isEmpty),
                  icon: Icons.photo,
                  onPressed: () async {
                    if (generalDocInterface.photo == null ||
                        generalDocInterface.photo!.isEmpty) {
                      snackBarFinalErrorFull(
                          context: context, e: 'No contiene foto dicho activo');
                    } else {
                      if (generalDocInterface.isValidPhoto()) {
                        showDialogComponent(context,
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.network(urlDoc(
                                    url: generalDocInterface.photo,
                                    context: context)),
                                Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: ButtonElevatorComponent(
                                      colorString: Theme.of(context)
                                          .colorScheme
                                          .onSecondary,
                                      onPressed: () async {
                                        Navigator.pop(context);
                                        await downloadFile(
                                            url: generalDocInterface.photo,
                                            context: context);
                                      },
                                      child: 'Descargar'),
                                )
                              ],
                            ));
                      } else {
                        await downloadFile(
                            url: generalDocInterface.photo, context: context);
                      }
                    }
                  }),
              ButtonIconComponent(
                  color: boolColor(generalDocInterface.docs.isEmpty),
                  icon: Icons.description,
                  onPressed: () {
                    if (generalDocInterface.docs.isEmpty) {
                      snackBarFinalErrorFull(
                          context: context,
                          e: 'No contiene documentos dicho activo');
                    } else {
                      showDialogComponent(context,
                          title: TitleComponent(
                            textContent: 'Documentos',
                            size: 16,
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: generalDocInterface.docs.map(
                              (e) {
                                return ButtonElevatorComponent(
                                    colorString: Theme.of(context)
                                        .colorScheme
                                        .onSecondary,
                                    onPressed: () async {
                                      await downloadFile(
                                          url: e.url, context: context);
                                      Navigator.pop(context);
                                    },
                                    child: e.name);
                              },
                            ).toList(),
                          ));
                    }
                  }),
              ButtonIconComponent(
                  color: boolColor(generalDocInterface.manuals.isEmpty),
                  icon: Icons.book,
                  onPressed: () {
                    if (generalDocInterface.manuals.isEmpty) {
                      snackBarFinalErrorFull(
                          context: context,
                          e: 'No contiene manuales dicho activo');
                    } else {
                      showDialogComponent(context,
                          title: TitleComponent(
                            textContent: 'Manuales',
                            size: 16,
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: generalDocInterface.manuals.map(
                              (e) {
                                return ButtonElevatorComponent(
                                    colorString: Theme.of(context)
                                        .colorScheme
                                        .onSecondary,
                                    onPressed: () async {
                                      await downloadFile(
                                          url: e.url, context: context);
                                      Navigator.pop(context);
                                    },
                                    child: e.name);
                              },
                            ).toList(),
                          ));
                    }
                  }),
            ],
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
                    label: 'MSGNRL09',
                  ),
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
                        enabled: false, controller: level, label: 'gp_level'),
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
                label: 'gp_request_date'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TextFieldComponent(
                enabled: false, controller: description, label: 'MSINPUT05'),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 80),
            child: Wrap(
              children: [
                // TextButtonWithIcon(label: 'Recambios', icon: Icons.list_alt, onClick: () {
                //   showDialogComponent(context, content: ,)
                // },),
                !shouldHideComponent('gmao_operations_edit', 'btn_tasks')
                    ? Padding(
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
                      )
                    : SizedBox.shrink(),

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
                canShowGeolocationButton()
                    ? TextButtonWithIcon(
                        label: 'Cómo llegar',
                        icon: Icons.map,
                        onClick: openMapPicker,
                      )
                    : const SizedBox.shrink(),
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
                monitoreoInterface == null &&
                        !shouldHideComponent(
                            'gmao_operations_edit', 'btn_request_recambios')
                    ? ReplacementListComponentGmaoOperations(
                        id: idAssetGeneral ?? 0,
                        idOrder: widget.id,
                        sendComment: handleSendComment,
                        label: 'Solicitar Recambios',
                        onChanged: (a) {},
                      )
                    : SizedBox.shrink(),
                monitoreoInterface == null &&
                        !shouldHideComponent(
                            'gmao_operations_edit', 'btn_list_recambios')
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: TextButtonWithIcon(
                          label: 'Solicitudes de recambio',
                          icon: Icons.request_page,
                          onClick: () async {
                            try {
                              // ignore: use_build_context_synchronously
                              final response =
                                  await GetHttpClientCustom().getDio(
                                context: context,
                                urlPath:
                                    'api/v1/gmao/spDemand/order/${widget.id}',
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
                                ScaffoldMessenger.of(context).showSnackBar(
                                    snackBarFinalError(errorMessage(e)));
                              }
                            }
                          },
                        ),
                      )
                    : SizedBox.shrink(),
              ],
            ),
          ),
        ],
        goBack: true,
        codeTitle: 'Órdenes pendientes',
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        floatingActionButton: valueState == 4 || valueState == null
            ? const SizedBox.shrink()
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                width: MediaQuery.of(context).size.width,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSecondary,
                ),
                child: ButtonElevatorComponent(
                  colorString: Theme.of(context).colorScheme.surface,
                  onPressed: openAccionesOrdenBottomSheet,
                  child: 'Acciones de orden',
                ),
              ));
  }
}
