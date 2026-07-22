import 'dart:async';
import 'dart:convert';
import 'dart:io';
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
import 'package:flutter_application_1/config/network_constants.dart';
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
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';
import 'package:flutter_application_1/repository/gmao_offline_repository.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class GmaoOperationsEditPage extends StatefulWidget {
  final int id;
  final int idIndividualAsset;

  /// Claves de campos habilitados por el config del servidor (ej. 'description',
  /// 'asset', 'technician'…). Lista vacía = mostrar todos (comportamiento anterior).
  final List<String> enabledFields;

  const GmaoOperationsEditPage(
      {super.key,
      required this.id,
      required this.idIndividualAsset,
      this.enabledFields = const []});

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
  String statusName = ''; // name_status del back (p. ej. "Ejecutada")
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
  TextEditingController createdAtController = TextEditingController();
  TextEditingController description = TextEditingController();
  TextEditingController notes = TextEditingController();
  // Campos adicionales controlados por config
  TextEditingController titleController = TextEditingController();
  TextEditingController estimatedTimeController = TextEditingController();
  TextEditingController maintenanceTypeController = TextEditingController();
  TextEditingController specialityController = TextEditingController();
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

  /// Devuelve true si el campo debe mostrarse según el config del servidor.
  /// Si no hay config (lista vacía) muestra todo (comportamiento anterior).
  bool _isFieldEnabled(String key) {
    if (widget.enabledFields.isEmpty) return true;
    return widget.enabledFields.contains(key);
  }

  bool shouldHideComponent(String componentKey, String subKey) {
    final tenantClientProvider =
        Provider.of<TenantClientProvider>(context, listen: false);
    return tenantClientProvider.hasToHideComponent(componentKey, subKey);
  }

  /// Tenants para los que se ocultan botones específicos.
  /// Para ocultar un botón a otro tenant, agrega su nombre (en minúsculas)
  /// a la lista correspondiente.
  static const List<String> _hideFinDeJornadaTenants = ['pumsa'];
  static const List<String> _hideFaltaRecambioTenants = ['pumsa'];
  static const List<String> _hideSolicitarRecambiosTenants = ['pumsa'];
  static const List<String> _hideListRecambiosTenants = ['pumsa'];
  static const List<String> _hideAssetDocButtonsTenants = ['pumsa'];

  /// Whitelist: tenants que SÍ pueden ver la geolocalización ("Cómo llegar").
  /// Por defecto nadie la ve; solo los tenants de esta lista. Para habilitarla
  /// a otro tenant, agrega su nombre (en minúsculas).
  static const List<String> _showGeolocationTenants = ['pumsa'];

  /// Devuelve true si el tenant actual está en [tenants].
  bool _isTenantHidden(List<String> tenants) {
    final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
    final tenancy = user.justTenant.toString().toLowerCase();
    return tenants.contains(tenancy);
  }

  /// Whitelist: true si el tenant actual está habilitado (pertenece a [tenants]).
  bool _isTenantAllowed(List<String> tenants) => _isTenantHidden(tenants);

  /// Nombres con los que el back marca una orden ya finalizada. Puede llegar
  /// como "Ejecutada" (p. ej. pumsa) o "Completada" (resto de tenants). En
  /// cualquiera de estos estados la orden es terminal.
  static const Set<String> _finishedStatusNames = {'ejecutada', 'completada'};

  /// True si la orden está finalizada según el NOMBRE de estado del back.
  /// Salvaguarda de front: algunos tenants devuelven la orden finalizada con
  /// un status_id que la app no trata como terminal, por lo que las acciones
  /// seguirían visibles. Al detectar el nombre finalizado, se ocultan todas.
  bool get _isFinishedByName =>
      _finishedStatusNames.contains(statusName.trim().toLowerCase());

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
    final geolocation =
        payload is Map ? payload['geolocation'] ?? payload : null;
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
      final response = await GetHttpClientCustom()
          .getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/geolocation-config',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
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
      final response = await GetHttpClientCustom()
          .getDio(
            context: context,
            loader: false,
            urlPath: urlPath,
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
      return normalizeGeolocation(response);
    } catch (_) {
      return null;
    }
  }

  Future<void> handleLoadGeolocation() async {
    final int individualAssetId = widget.idIndividualAsset;
    try {
      final infoResponse = await GetHttpClientCustom()
          .getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/individual/info/$individualAssetId',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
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
      if (asset2Id != null) {
        geolocation = await getGeolocationByPath(
            'api/v1/gmao/asset2/$asset2Id/geolocation');
      }
      if (geolocation == null && buildingId != null) {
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
    // Whitelist por tenant: por defecto nadie ve la geolocalización.
    print(
        'canShowGeolocationButton: latitudeAsset=$latitudeAsset, longitudeAsset=$longitudeAsset');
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
      // URL universal oficial de Google Maps: muestra la ubicación exacta en el
      // mapa (sin iniciar navegación). Abre la app nativa si está instalada, o
      // el navegador como fallback. El usuario decide si pide la ruta.
      final Uri mapsUri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
      await launchUrl(mapsUri, mode: LaunchMode.externalApplication);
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
      // Solo centra el mapa en la ubicación (sin navigate=yes); el usuario
      // decide si inicia la navegación desde Waze.
      final Uri wazeUri = Uri.parse('waze://?ll=$lat,$lng');
      final Uri fallbackUri = Uri.parse('https://waze.com/ul?ll=$lat,$lng');
      if (await canLaunchUrl(wazeUri)) {
        await launchUrl(wazeUri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
      }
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
    final isOnline =
        Provider.of<ConnectivityProvider>(context, listen: false).isOnline;
    final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);
    // Cargar detalle de la orden y lista de repuestos en paralelo (no en serie)
    final registerFuture = repo.getOrderDetail(context, widget.id);
    handleGetPriority();
    handleGetStatus();
    if (_isTenantAllowed(_showGeolocationTenants)) {
      handleLoadGeolocation();
    }
    if (isOnline) {
      handleGetComments();
      await handleGetReplacement(); // necesario para marcar repuestos de la orden
    }
    // handleRegister cierra el loader en cuanto tiene el detalle; geolocalización va en segundo plano
    await handleRegister(preFetchedRegister: registerFuture);
  }

  // api/v1/gmao/status/list (desde API o caché offline)
  handleGetStatus() async {
    try {
      final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);
      final listData = await repo.getStatusList(context);
      final List<DropdownMenuItem> listRaw = [];
      for (var element in listData) {
        listRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name_status']?.toString() ?? '',
            colorString: Theme.of(context).colorScheme.outline,
          ),
        ));
      }
      if (mounted) {
        setState(() {
          state = listRaw;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
      }
    }
  }

  handleGetComments() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom()
          .getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/message/order/${widget.id}',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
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
    } on TimeoutException {
      // Sin respuesta; comentarios quedarán vacíos
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  /// Envía actualización de la orden al API o la encola si estamos offline.
  /// Si la petición tarda demasiado (sin red real), encola para evitar ANR.
  Future<void> _submitOrderUpdate(
    Map<String, dynamic> formMap,
    String actionName, {
    VoidCallback? onSuccess,
    bool popAfter = false,
  }) async {
    final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);

    Future<void> saveOffline() async {
      await repo.enqueueSync(
        orderId: widget.id,
        action: actionName,
        method: 'POST',
        urlPath: 'api/v1/gmao/order2/${widget.id}',
        body: formMap,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
            'Guardado localmente. Se enviará al reconectar.'));
      }
      detenerTimer();
      onSuccess?.call();
      if (popAfter && mounted) Navigator.pop(context, true);
    }

    if (repo.isOnline) {
      try {
        await GetHttpClientCustom()
            .postDio(
              context: context,
              urlPath: 'api/v1/gmao/order2/${widget.id}',
              jsonData: FormData.fromMap(formMap),
            )
            .timeout(
              NetworkConstants.requestTimeout,
              onTimeout: () =>
                  throw TimeoutException(NetworkConstants.timeoutMessage),
            );
        detenerTimer();
        await handleRegister();
        onSuccess?.call();
        if (popAfter && mounted) Navigator.pop(context, true);
      } on DioException {
        await saveOffline();
      } on TimeoutException {
        await saveOffline();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(snackBarFinalError(e.toString()));
        }
      }
    } else {
      await saveOffline();
    }
  }

  handleFiles(Map register) {
    final List filesRaw = register['file'] != null && register['file'] != ''
        ? jsonDecode(register['file'])
        : [];
    final List<Map> newFiles = filesRaw is List<Map>
        ? List<Map>.from(filesRaw)
        : filesRaw
            .map<Map>((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    if (mounted) {
      setState(() {
        files = newFiles;
      });
    }
  }

  handleRegister({Future<Map?>? preFetchedRegister}) async {
    try {
      final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);
      final register = preFetchedRegister != null
          ? await preFetchedRegister
          : await repo.getOrderDetail(context, widget.id);
      if (register == null) {
        if (mounted) {
          closeDialog(context);
          ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
              'No se pudo cargar la orden. Sin conexión, solo se pueden abrir órdenes ya descargadas.'));
        }
        return;
      }
      final response = {'data': register};

      // Marcar repuestos de la orden en un solo paso (evitar N setState)
      final List replacementRaw = register['order_spare_parts'] ?? [];
      final Set<int> orderSparePartIds = replacementRaw
          .map((e) => dynamicToInt(e?["spare_part"]?['id']))
          .whereType<int>()
          .toSet();
      final List<Map> updatedReplacement = replacement.map<Map>((r) {
        final id = dynamicToInt(r['id']);
        return id != null && orderSparePartIds.contains(id)
            ? {...r, 'status': true}
            : Map<String, dynamic>.from(r);
      }).toList();

      if (register['monitor'] is Map) {
        monitoreoInterface =
            GmaoMonitoreoInterface.fromJson(register['monitor']);
      }

      handleFiles(register);
      List<Map> normalize = [];
      if (register['tasks'] != null) {
        for (var element in register['tasks']) {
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

      final asset01 = register['individual']?['asset'];
      final List<GeneralDocInterface> docs = asset01?['documents'] is String &&
              asset01!['documents'].toString().contains('url')
          ? (jsonDecode(asset01['documents']) as List)
              .map((e) => GeneralDocInterface(
                  name: e['name']?.toString() ?? '',
                  url: e['url']?.toString() ?? ''))
              .toList()
          : [];
      final List<GeneralDocInterface> manuals = asset01?['manual'] is String &&
              asset01!['manual'].toString().contains('url')
          ? (jsonDecode(asset01['manual']) as List)
              .map((e) => GeneralDocInterface(
                  name: e['name']?.toString() ?? '',
                  url: e['url']?.toString() ?? ''))
              .toList()
          : [];

      // Un solo setState con todo el formulario principal para pintar la pantalla rápido
      if (mounted) {
        setState(() {
          replacement.clear();
          replacement.addAll(updatedReplacement);
          formRaw = response;
          requestPerson.text =
              register['executor']?['staff']?['fullname']?.toString() ??
                  register['staff']?['fullname']?.toString() ??
                  '';
          valuePriority = register['priority_id'];
          valueState = register['status_id'];
          statusName = register['status'] is Map
              ? (register['status']['name_status']?.toString() ?? '')
              : register['status']?.toString() ?? '';
          level.text = register['severity']?['name'] ?? '';
          dateRequest.text = register['start_date'] ?? '';
          createdAtController.text = register['created_at']?.toString() ?? '';
          description.text = register['description_order'] ?? '';
          titleController.text = register['title']?.toString() ?? '';
          estimatedTimeController.text =
              register['estimated_time']?.toString() ?? '';
          maintenanceTypeController.text =
              register['type']?['name_maintenancetype']?.toString() ?? '';
          specialityController.text =
              register['speciality']?['name_speciality']?.toString() ??
                  register['speciality']?['name']?.toString() ??
                  '';
          pauseTime = DateTime.tryParse(register['date_pause_time'] ?? '');
          hs = int.tryParse(register['hs']?.toString() ?? '') ?? 0;
          taskss = normalize;
          taskToBackend = normalize.map((e) {
            final Map registeBack = e['#register_backend'];
            return {...registeBack, 'execute': e['#select']};
          }).toList();
          if (monitoreoInterface == null && asset01 != null) {
            idAssetInidivual = register['individual']['id'];
            assetIndividual.text =
                register['individual']['asset']['name_asset'] ?? '';
            idAssetGeneral = register['individual']['asset']['id'];
            generalDocInterface = GmaoAssetInterface(
                id: asset01['id'],
                others: asset01,
                docs: docs,
                manuals: manuals,
                photo: asset01['photo']);
          }
        });
      }

      if (preFetchedRegister != null) {
        closeDialog(context);
      }
      handleHs();

      // Cargar geolocalización, ubicación y tipo en segundo plano (no bloquear la UI)
      if (repo.isOnline && idAssetInidivual is int) {
        handleLocation();
        handleTypeAsset();
      }
    } on DioException catch (e) {
      if (mounted) {
        closeDialog(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleTypeAsset() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom()
          .getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/asset2/individual/$idAssetInidivual',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
      final register = response['data'];
      if (mounted) {
        setState(() {
          typeAsset.text = register;
        });
      }
    } on TimeoutException {
      // Sin respuesta; tipo de activo quedará vacío
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleSendComment(String message) async {
    final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);

    Future<void> saveCommentOffline() async {
      await repo.enqueueSync(
        orderId: widget.id,
        action: 'add_comment',
        method: 'POST',
        urlPath: 'api/v1/gmao/message/create',
        body: {'order_id': widget.id, 'message': message},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
            'Comentario guardado localmente. Se enviará al reconectar.'));
      }
    }

    if (!repo.isOnline) {
      await saveCommentOffline();
      return;
    }
    try {
      await GetHttpClientCustom()
          .postDio(
            context: context,
            urlPath: 'api/v1/gmao/message/create',
            jsonData:
                FormData.fromMap({'order_id': widget.id, 'message': message}),
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Comentario añadido correctamente'));
      }
      await handleGetComments();
    } on TimeoutException {
      await saveCommentOffline();
    } on DioException {
      await saveCommentOffline();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
      }
    }
  }

  handleLocation() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom()
          .getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/individual/location/$idAssetInidivual',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
      final register = response['data'];
      if (mounted) {
        setState(() {
          location.text = register;
        });
      }
    } on TimeoutException {
      // Sin conexión o servidor lento; dejar ubicación vacía
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  handleUpDoc(File file) async {
    final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);
    if (!repo.isOnline) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            'Sin conexión. No se puede subir el documento.'));
      }
      return;
    }
    final docRenamed = renameFileGeneral(file);
    try {
      final formData = FormData();
      final FormData formDataFull =
          await multipleFiles(images: [docRenamed], formData: formData);
      if (mounted) {
        await GetHttpClientCustom()
            .postDio(
              context: context,
              urlPath: 'api/v1/gmao/order2/docs/${widget.id}',
              jsonData: formDataFull,
            )
            .timeout(
              NetworkConstants.requestTimeout,
              onTimeout: () =>
                  throw TimeoutException(NetworkConstants.timeoutMessage),
            );
      }
      handleRegister();
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalError(NetworkConstants.timeoutUserMessage));
      }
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
          await _submitOrderUpdate(
            {
              'date_pause_time': currentTime.toString(),
              'status_id': 7,
              '_method': 'PUT',
              'tasks': jsonEncode(taskToBackend),
              'hs': hs,
            },
            'continuar',
            onSuccess: onAfterPressed?.call,
          );
        },
        child: 'Continuar');
  }

  Widget btnFinDeJornada({VoidCallback? onAfterPressed}) {
    if (_isTenantHidden(_hideFinDeJornadaTenants) ||
        shouldHideComponent('gmao_operations_edit', 'btn_fin_de_jornada')) {
      return SizedBox.shrink();
    }
    return ButtonElevatorComponent(
        colorBg: Theme.of(context).colorScheme.onSurface,
        colorString: Theme.of(context).colorScheme.surface,
        onPressed: () async {
          final DateTime currentTime = DateTime.timestamp();
          await _submitOrderUpdate(
            {
              'date_pause_time': currentTime.toString(),
              'status_id': 11,
              '_method': 'PUT',
              'tasks': jsonEncode(taskToBackend),
              'hs': hs,
            },
            'fin_jornada',
            onSuccess: onAfterPressed?.call,
            popAfter: true,
          );
        },
        child: 'Fin de jornada');
  }

  Widget btnPausar({VoidCallback? onAfterPressed}) {
    return ButtonElevatorComponent(
      onPressed: () async {
        final DateTime currentTime = DateTime.timestamp();
        await _submitOrderUpdate(
          {
            'date_pause_time': currentTime.toString(),
            'status_id': 6,
            'hs': hs,
            'tasks': jsonEncode(taskToBackend),
            '_method': 'PUT',
          },
          'pausar',
          onSuccess: onAfterPressed?.call,
        );
      },
      child: 'Pausar',
      colorString: Theme.of(context).colorScheme.surface,
    );
  }

  Widget btnFaltaRecambio({VoidCallback? onAfterPressed}) {
    if (_isTenantHidden(_hideFaltaRecambioTenants) ||
        shouldHideComponent(
            'gmao_operations_edit', 'btn_no_work_by_recambios')) {
      return SizedBox.shrink();
    }
    return ButtonElevatorComponent(
      onPressed: () async {
        final DateTime currentTime = DateTime.timestamp();
        await _submitOrderUpdate(
          {
            'date_pause_time': currentTime.toString(),
            'tasks': jsonEncode(taskToBackend),
            '_method': 'PUT',
            'status_id': 14,
            'hs': hs,
          },
          'falta_recambio',
          onSuccess: onAfterPressed?.call,
          popAfter: true,
        );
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
        await _submitOrderUpdate(
          {
            'date_pause_time': currentTime.toString(),
            'tasks': jsonEncode(taskToBackend),
            'status_id': 7,
            'hs': hs,
            '_method': 'PUT',
          },
          'reanudar',
          onSuccess: () async {
            if (monitoreoInterface is GmaoMonitoreoInterface) {
              await redirectMonitoreo();
            }
            onAfterPressed?.call();
          },
        );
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
    await _submitOrderUpdate(
      {
        'date_pause_time': currentTime.toString(),
        'date_end_time': currentTime.toString(),
        'make_checklist': makeChecklist,
        'status_id': 4,
        'comments': notes.text,
        'tasks': jsonEncode(taskToBackend),
        '_method': 'PUT',
        'hs': hs,
      },
      'finalizar',
      onSuccess: () {
        // Cierra el diálogo de notas; _submitOrderUpdate hace el pop de la
        // página (popAfter) para volver al listado tras finalizar.
        if (mounted) closeDialog(context);
      },
      popAfter: true,
    );
  }

  handleSendFinalizarNoRegister(String comment) async {
    final DateTime currentTime = DateTime.timestamp();
    final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);
    final formMap = {
      'date_pause_time': currentTime.toString(),
      'date_end_time': currentTime.toString(),
      'status_id': 4,
      'comments': comment,
      'tasks': jsonEncode(taskToBackend),
      '_method': 'PUT',
      'hs': hs,
    };

    Future<void> saveOffline() async {
      await repo.enqueueSync(
        orderId: widget.id,
        action: 'finalizar_no_register',
        method: 'POST',
        urlPath: 'api/v1/gmao/order2/${widget.id}',
        body: formMap,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
            'Guardado localmente. Se enviará al reconectar.'));
      }
    }

    if (!repo.isOnline) {
      await saveOffline();
      return;
    }
    try {
      await GetHttpClientCustom()
          .postDio(
            context: context,
            urlPath: 'api/v1/gmao/order2/${widget.id}',
            jsonData: FormData.fromMap(formMap),
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
    } on TimeoutException {
      await saveOffline();
    } on DioException {
      await saveOffline();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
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
          Navigator.pop(context);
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

  Future<void> initTimerOrder() async {
    final DateTime currentTime = DateTime.timestamp();
    await GetHttpClientCustom()
        .postDio(
          context: context,
          urlPath: 'api/v1/gmao/order2/${widget.id}',
          jsonData: FormData.fromMap({
            'date_start_time': currentTime.toString(),
            'tasks': jsonEncode(taskToBackend),
            'date_pause_time': currentTime.toString(),
            'status_id': 7,
            'hs': '0',
            '_method': 'PUT'
          }),
        )
        .timeout(
          NetworkConstants.requestTimeout,
          onTimeout: () =>
              throw TimeoutException(NetworkConstants.timeoutMessage),
        );
  }

  Widget btnIniciar({VoidCallback? onAfterPressed}) {
    return ButtonElevatorComponent(
        onPressed: () async {
          if (hideDialogEpisRequiredIniciar()) {
            final repo =
                Provider.of<GmaoOfflineRepository>(context, listen: false);
            if (!repo.isOnline) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
                    'Sin conexión. No se puede iniciar la orden ahora.'));
              }
              return;
            }
            try {
              await initTimerOrder();
              await handleRegister();
              print('Orden iniciada, redirigiendo a monitoreo');
              Navigator.pop(context);
              redirectMonitoreo();
              if (mounted) onAfterPressed?.call();
            } on TimeoutException {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    snackBarFinalError(NetworkConstants.timeoutUserMessage));
              }
            } on DioException catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(snackBarFinalError(errorMessage(e)));
              }
            }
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
                                    final dialogCtx = context;
                                    try {
                                      await GetHttpClientCustom()
                                          .postDio(
                                            context: context,
                                            urlPath: 'api/v1/gmao/order2/epis',
                                            jsonData: FormData.fromMap({
                                              'epis_approved': 0,
                                              'id': widget.id,
                                            }),
                                          )
                                          .timeout(
                                            NetworkConstants.requestTimeout,
                                            onTimeout: () =>
                                                throw TimeoutException(
                                                    NetworkConstants
                                                        .timeoutMessage),
                                          );
                                      if (mounted) {
                                        Navigator.pop(
                                            dialogCtx, {'episCancel': true});
                                      }
                                    } on TimeoutException {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                NetworkConstants
                                                    .timeoutUserMessage));
                                        Navigator.pop(dialogCtx);
                                      }
                                    } on DioException catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                errorMessage(e)));
                                        Navigator.pop(dialogCtx);
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                e.toString()));
                                        Navigator.pop(dialogCtx);
                                      }
                                    }
                                  },
                                  child: 'Rechazar'),
                              ButtonElevatorComponent(
                                  colorString:
                                      Theme.of(context).colorScheme.surface,
                                  onPressed: () async {
                                    final dialogContext = context;
                                    final repo =
                                        Provider.of<GmaoOfflineRepository>(
                                            context,
                                            listen: false);
                                    if (!repo.isOnline) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                'Sin conexión. No se puede iniciar la orden ahora.'));
                                        Navigator.pop(dialogContext);
                                      }
                                      return;
                                    }
                                    try {
                                      await GetHttpClientCustom()
                                          .postDio(
                                            loader: false,
                                            context: context,
                                            urlPath: 'api/v1/gmao/order2/epis',
                                            jsonData: FormData.fromMap({
                                              'epis_approved': 1,
                                              'id': widget.id,
                                            }),
                                          )
                                          .timeout(
                                            NetworkConstants.requestTimeout,
                                            onTimeout: () =>
                                                throw TimeoutException(
                                                    NetworkConstants
                                                        .timeoutMessage),
                                          );
                                      await initTimerOrder().timeout(
                                        NetworkConstants.requestTimeout,
                                        onTimeout: () => throw TimeoutException(
                                            NetworkConstants.timeoutMessage),
                                      );
                                      if (mounted) {
                                        Navigator.pop(dialogContext);
                                        handleRegister();
                                      }
                                    } on TimeoutException {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                NetworkConstants
                                                    .timeoutUserMessage));
                                        Navigator.pop(dialogContext);
                                      }
                                    } on DioException catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                errorMessage(e)));
                                        Navigator.pop(dialogContext);
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(snackBarFinalError(
                                                e.toString()));
                                        Navigator.pop(dialogContext);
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

  // api/v1/gmao/priority/list (desde API o caché offline)
  handleGetPriority() async {
    try {
      final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);
      final listData = await repo.getPriorityList(context);
      final List<DropdownMenuItem> listPriorityRaw = [];
      for (var element in listData) {
        listPriorityRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name_priority']?.toString() ?? '',
            colorString: Theme.of(context).colorScheme.outline,
          ),
        ));
      }
      if (mounted) {
        setState(() {
          priority = listPriorityRaw;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.toString()));
      }
    }
  }

  handleGetReplacement() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom()
          .getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/spareparts',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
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
    } on TimeoutException {
      // Sin respuesta; repuestos quedarán vacíos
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
    if (valueState == null || _isFinishedByName) {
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
    if (valueState == null || _isFinishedByName) return [];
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
    if (valueState == 4 || valueState == null || _isFinishedByName) return;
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
                      color: Theme.of(context)
                          .colorScheme
                          .outline
                          .withValues(alpha: 0.4),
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
              if (!_isTenantHidden(_hideAssetDocButtonsTenants))
                ButtonIconComponent(
                    color: boolColor(generalDocInterface.photo == null ||
                        generalDocInterface.photo!.isEmpty),
                    icon: Icons.photo,
                    badgeCount: (generalDocInterface.photo == null ||
                            generalDocInterface.photo!.isEmpty)
                        ? 0
                        : 1,
                    onPressed: () async {
                      if (generalDocInterface.photo == null ||
                          generalDocInterface.photo!.isEmpty) {
                        snackBarFinalErrorFull(
                            context: context,
                            e: 'No contiene foto dicho activo');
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
              if (!_isTenantHidden(_hideAssetDocButtonsTenants))
                ButtonIconComponent(
                    color: boolColor(generalDocInterface.docs.isEmpty),
                    icon: Icons.description,
                    badgeCount: generalDocInterface.docs.length,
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
              if (!_isTenantHidden(_hideAssetDocButtonsTenants))
                ButtonIconComponent(
                    color: boolColor(generalDocInterface.manuals.isEmpty),
                    icon: Icons.book,
                    badgeCount: generalDocInterface.manuals.length,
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
              ButtonIconComponent(
                  color: boolColor(files.isEmpty),
                  icon: Icons.attach_file,
                  badgeCount: files.length,
                  onPressed: () {
                    if (files.isEmpty) {
                      snackBarFinalErrorFull(
                          context: context,
                          e: 'No contiene documentos dicha orden');
                    } else {
                      showDialogComponent(context,
                          title: TitleComponent(
                            textContent: 'Documentos de la orden',
                            size: 16,
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: files.map(
                              (e) {
                                return ButtonElevatorComponent(
                                    colorString: Theme.of(context)
                                        .colorScheme
                                        .onSecondary,
                                    onPressed: () async {
                                      await downloadFile(
                                          url: e['url'], context: context);
                                      Navigator.pop(context);
                                    },
                                    child: (e['name'] ?? '').toString());
                              },
                            ).toList(),
                          ));
                    }
                  }),
            ],
          ),
          // ── Activo / Monitoreo ──────────────────────────────────────────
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
              : _isFieldEnabled('asset')
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: TextFieldComponent(
                        enabled: false,
                        controller: assetIndividual,
                        label: 'MSGNRL09',
                      ),
                    )
                  : const SizedBox.shrink(),
          // ── Título ─────────────────────────────────────────────────────
          if (_isFieldEnabled('title') && titleController.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false, controller: titleController, label: 'Título'),
            ),
          // ── Ubicación ───────────────────────────────────────────────────
          if (_isFieldEnabled('building'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false, controller: location, label: 'gp_location'),
            ),
          // ── Técnico / Prioridad ─────────────────────────────────────────
          if (_isFieldEnabled('technician') || _isFieldEnabled('priority'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  if (_isFieldEnabled('technician'))
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                            right: _isFieldEnabled('priority') ? 6 : 0),
                        child: TextFieldComponent(
                            enabled: false,
                            controller: requestPerson,
                            label: 'Solicitante'),
                      ),
                    ),
                  if (_isFieldEnabled('priority'))
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                            left: _isFieldEnabled('technician') ? 6 : 0),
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
          // ── Estado / Nivel ──────────────────────────────────────────────
          if (_isFieldEnabled('status'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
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
          // ── Fecha de inicio ─────────────────────────────────────────────
          if (_isFieldEnabled('start_date'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false,
                  controller: dateRequest,
                  label: 'gp_request_date'),
            ),
          // ── Fecha de creación ───────────────────────────────────────────
          if (_isFieldEnabled('created_at'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false,
                  controller: createdAtController,
                  label: 'Fecha de creación'),
            ),
          // ── Descripción ─────────────────────────────────────────────────
          if (_isFieldEnabled('description'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false, controller: description, label: 'MSINPUT05'),
            ),
          // ── Especialidad ────────────────────────────────────────────────
          if (_isFieldEnabled('speciality'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false,
                  controller: specialityController,
                  label: 'Especialidad'),
            ),
          // ── Tiempo estimado ─────────────────────────────────────────────
          if (_isFieldEnabled('estimated_time'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false,
                  controller: estimatedTimeController,
                  label: 'Tiempo estimado'),
            ),
          // ── Tipo de mantenimiento ───────────────────────────────────────
          if (_isFieldEnabled('maintenance_type'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFieldComponent(
                  enabled: false,
                  controller: maintenanceTypeController,
                  label: 'Tipo de mantenimiento'),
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
                  label: 'Subir Foto',
                  icon: Icons.add_a_photo,
                  onClick: () async {
                    final File? image = await showDialog<File?>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Seleccionar imagen'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.camera_alt),
                              title: const Text('Tomar Foto'),
                              onTap: () async {
                                final file = await imageCamera();
                                if (mounted) Navigator.pop(dialogContext, file);
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.photo_library),
                              title: const Text('Galería'),
                              onTap: () async {
                                final file = await imageGallery();
                                if (mounted) Navigator.pop(dialogContext, file);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                    if (image != null) {
                      handleUpDoc(image);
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
                        !_isTenantHidden(_hideSolicitarRecambiosTenants) &&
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
                        !_isTenantHidden(_hideListRecambiosTenants) &&
                        !shouldHideComponent(
                            'gmao_operations_edit', 'btn_list_recambios')
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: TextButtonWithIcon(
                          label: 'Solicitudes de recambio',
                          icon: Icons.request_page,
                          onClick: () async {
                            try {
                              final response = await GetHttpClientCustom()
                                  .getDio(
                                    context: context,
                                    urlPath:
                                        'api/v1/gmao/spDemand/order/${widget.id}',
                                  )
                                  .timeout(
                                    NetworkConstants.requestTimeout,
                                    onTimeout: () => throw TimeoutException(
                                        NetworkConstants.timeoutMessage),
                                  );
                              final register = response['data'];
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
                            } on TimeoutException {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    snackBarFinalError(
                                        NetworkConstants.timeoutUserMessage));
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
        floatingActionButton: valueState == 4 ||
                valueState == null ||
                _isFinishedByName
            ? const SizedBox.shrink()
            : Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
