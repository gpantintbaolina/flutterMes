import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaExpeditionProviders extends StatefulWidget {
  const SgaExpeditionProviders({
    super.key,
  });

  @override
  State<SgaExpeditionProviders> createState() => _SgaExpeditionProvidersState();
}

class _SgaExpeditionProvidersState extends State<SgaExpeditionProviders> {
  int _currentStep = 0;
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _filteredSavedList = [];
  final List<Map<String, dynamic>> _repairList = [];
  final Map<int, dynamic> _selectedProviderByRepairIndex = {};
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Selector desde API
  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  List<dynamic> providers = [];
  dynamic _selectedOption;

  // Ubicaciones internas por almacen
  List<dynamic> internalOptions = [];
  dynamic selectedInternalOption;

  // Datos guardados por almacén
  // ignore: unused_field
  List<Map<String, dynamic>>? _savedByWarehouse;
  List<Map<String, dynamic>> _savedList = [];
  final Map<int, TextEditingController> _rowControllers = {};
  final Map<int, TextEditingController> _descRowControllers = {};
  String _lastNif = '';
  String _lastNombre = '';

  // Campos requeridos para el siguiente paso
  final TextEditingController nameController = TextEditingController();
  final TextEditingController nifController = TextEditingController();
  bool canProcedProviders = false;
  Timer? _providersTimer;

  @override
  void initState() {
    super.initState();
    nameController.addListener(_scheduleFetchProviders);
    nifController.addListener(_scheduleFetchProviders);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchOptions();
    });
  }

  Future<void> _fetchOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list', // ajustar si aplica
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      setState(() {
        _apiOptions = data;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar las opciones'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  Future<void> fetchproviders() async {
    setState(() => _loadingOptions = true);
    try {
      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        jsonData: FormData.fromMap(
            {'nombre': nameController.text, 'nif': nifController.text}),
        urlPath:
            'api/v1/sga/articles/transfers/sap/providers', // ajustar si aplica
      );
      final data = jsonDecode(res.data)['data']['proveedores'];
      setState(() {
        providers = data;
      });
      print(providers);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se consigui proveedores por dichos campos'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  void _scheduleFetchProviders() {
    final nombre = nameController.text.trim();
    final nif = nifController.text.trim();
    final hasNombre = nombre.isNotEmpty;
    final hasNif = nif.isNotEmpty;
    final changed = (nombre != _lastNombre) || (nif != _lastNif);
    if ((hasNombre || hasNif) && changed) {
      _lastNombre = nombre;
      _lastNif = nif;
      _providersTimer?.cancel();
      _providersTimer = Timer(const Duration(seconds: 4), () async {
        await fetchproviders();
        if (mounted)
          setState(() => canProcedProviders = _apiOptions.isNotEmpty);
      });
    }
  }

  List<DropdownMenuItem> itemsPRoviders() {
    return providers
        .map((p) => DropdownMenuItem(
              value: jsonEncode(p),
              child: Text(p['NAME1']?.toString() ?? ''),
            ))
        .toList();
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    return opts.map((o) {
      if (o is Map) {
        final val = o['id'] ?? o['value'] ?? o['code'] ?? o;
        final label =
            (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
                .toString();
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
  }

  handleArticlesFetch(v) async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/stocks/articles/${v.toString()}',
        loader: true,
      );
      final List<dynamic> data = res['data'];
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(data);
        setState(() {
          _savedByWarehouse = list;
          _savedList = list;
          _filteredSavedList = List<Map<String, dynamic>>.from(list);
          _repairList.clear();
          _rowControllers.clear();
          _descRowControllers.clear();
          for (int i = 0; i < _savedList.length; i++) {
            final s = int.tryParse('${_savedList[i]['stock_quantity']}') ?? 0;
            _rowControllers[i] = TextEditingController(text: '0');
            _descRowControllers[i] = TextEditingController();
          }
        });
      }
    } catch (_) {}
  }

  handleSubmit() async {
    // Lógica para enviar el formulario

    final FormData form = FormData.fromMap({
      'id_warehouse_to': null,
      'id_warehouse_from': _selectedOption,
      'vehicle_plate': null,
      'datetime': DateTime.now().toIso8601String(),
      'articles': _repairList
          .map((e) => {
                'id': (e as Map)['article']['id'],
                'quantity': (e as Map)['quantity'] ?? 0,
                'location_inner_id': (e as Map)['location_inner_id'],
                'provider_selected_id':
                    _selectedProviderByRepairIndex[_repairList.indexOf(e)],
              })
          .toList(),
      'status_id': 4,
      'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
    });

    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/transfers/create/moving/articles/storeMovingArticleToProvider', // ajustar si aplica
        jsonData: form,
      );
      print(form);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Formulario enviado correctamente'),
        );
        Navigator.of(context).pop(); // Volver a la pantalla anterior
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        Stepper(
          currentStep: _currentStep,
          physics: NeverScrollableScrollPhysics(),
          onStepContinue: () {
            if (_currentStep == 0) {
              if (!(_formKey.currentState?.validate() ?? false) &&
                  providers.isEmpty) return;
              setState(() => _currentStep = 1);
            } else if (_currentStep == 1) {
              if (!(_formKey.currentState?.validate() ?? false)) return;
              handleSubmit();
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) setState(() => _currentStep--);
          },
          steps: [
            Step(
              title: const Text('Seleccionar artículos'),
              isActive: _currentStep >= 0,
              state: _currentStep > 0 ? StepState.complete : StepState.indexed,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  _loadingOptions
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: LinearProgressIndicator(),
                        )
                      : SelectComponent(
                          label: 'Seleccionar un almacén',
                          items: _buildItems(_apiOptions),
                          value: _selectedOption,
                          onChanged: (v) async {
                            setState(() {
                              _selectedOption = v;
                              selectedInternalOption = null;
                              final sel = _apiOptions.firstWhere(
                                (o) {
                                  if (o is Map) {
                                    final val =
                                        o['id'] ?? o['value'] ?? o['code'] ?? o;
                                    return val == v;
                                  }
                                  return o == v;
                                },
                                orElse: () => null,
                              );
                              internalOptions = (sel is Map &&
                                      sel['locations_into_warehouse'] is List)
                                  ? List<dynamic>.from(
                                      sel['locations_into_warehouse'])
                                  : [];
                              handleArticlesFetch(v);
                            });
                          },
                          validator: (v) => v == null ? 'Requerido' : null,
                        ),
                  const SizedBox(height: 12),
                  Text('Buscar proveedor',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  ListTile(
                    title: Text(
                      'Nombre o NIF para buscar proveedores.',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                    subtitle: Text(
                      'Este paso es requerido',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                  SizedBox(height: 24),
                  Text('${providers.length} proveedores encontrados'),
                  Text(
                      '${_repairList.isEmpty ? 0 : _repairList.map((e) => e['quantity']).reduce((a, b) => a + b).toString()} artículos seleccionados para reparar'),
                  SizedBox(height: 24),
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: nifController,
                    decoration: const InputDecoration(
                      labelText: 'Nif',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_savedList.isNotEmpty) ...[
                    TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        labelText: 'Buscar artículo',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (value) {
                        _debounce?.cancel();
                        _debounce =
                            Timer(const Duration(milliseconds: 500), () {
                          final q = value.trim().toLowerCase();
                          setState(() {
                            _filteredSavedList = _savedList
                                .where((e) {
                                  final a = e['article'];
                                  final n = (a is Map
                                          ? (a['short_desc']?.toString() ?? '')
                                          : '')
                                      .toLowerCase();
                                  return n.contains(q);
                                })
                                .map((e) => Map<String, dynamic>.from(e))
                                .toList();
                          });
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text('Artículos guardados en almacén'),
                    const SizedBox(height: 8),
                    Column(
                      children: List.generate(_filteredSavedList.length, (i) {
                        final item = _filteredSavedList[i];
                        final originalIndex = _savedList
                            .indexWhere((e) => e['article'] == item['article']);
                        if (originalIndex == -1) return const SizedBox();
                        final article = item['article'];
                        final name = (article is Map)
                            ? (article['short_desc']?.toString() ?? '')
                            : '';

                        final saved = int.tryParse(
                                '${_savedList[originalIndex]['stock_quantity']}') ??
                            0;
                        final ctrl = _rowControllers[originalIndex] ??
                            TextEditingController(text: '0');
                        _rowControllers[originalIndex] = ctrl;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold)),
                                        Text('Disponible: $saved'),
                                        Text(
                                            'Ubicación: ${item['location_inner']?['name'] ?? ''}')
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 90,
                                    child: TextField(
                                      controller: ctrl,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly
                                      ],
                                      decoration: const InputDecoration(
                                          isDense: true,
                                          border: OutlineInputBorder()),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () {
                                    final qty = int.tryParse(ctrl.text) ?? 0;
                                    if (qty <= 0) return;
                                    final available = int.tryParse(
                                            '${_savedList[originalIndex]['stock_quantity']}') ??
                                        0;
                                    final useQty =
                                        qty > available ? available : qty;
                                    if (useQty == 0) return;
                                    // Agregar / actualizar en _repairList
                                    final articleId =
                                        (article is Map) ? article['id'] : null;
                                    final idxRepair = _repairList.indexWhere(
                                        (r) =>
                                            (r['article'] as Map?)?['id'] ==
                                            articleId);
                                    // actualizar o agregar si no existe y si tienen misma ubicación interna
                                    if (idxRepair >= 0) {
                                      final existing = _repairList[idxRepair];
                                      final idxLocationInnerExisting =
                                          _repairList.indexWhere((r) =>
                                              (r['article'] as Map?)?['id'] ==
                                                  articleId &&
                                              r['location_inner_id'] ==
                                                  item['location_inner_id']);
                                      if (idxLocationInnerExisting == -1) {
                                        _repairList.add({
                                          'article': article,
                                          'quantity': useQty,
                                          'location_inne r_id':
                                              item['location_inner_id'],
                                          'location_inner':
                                              item['location_inner'],
                                          'providers': (article is Map &&
                                                  article['providers'] is List)
                                              ? List<Map<String, dynamic>>.from(
                                                  article['providers'])
                                              : <Map<String, dynamic>>[],
                                        });
                                      } else {
                                        _repairList[idxLocationInnerExisting]
                                            ['quantity'] = (_repairList[
                                                    idxLocationInnerExisting]
                                                ['quantity'] as int) +
                                            useQty;
                                      }
                                      //   &&
                                      //     item['location_inner_id'] ==
                                      //         _repairList[idxRepair]
                                      //             ['location_inner']['id']
                                    }
                                    if (idxRepair == -1) {
                                      _repairList.add({
                                        'article': article,
                                        'quantity': useQty,
                                        'location_inner_id':
                                            item['location_inner_id'],
                                        'location_inner':
                                            item['location_inner'],
                                        'providers': (article is Map &&
                                                article['providers'] is List)
                                            ? List<Map<String, dynamic>>.from(
                                                article['providers'])
                                            : <Map<String, dynamic>>[],
                                      });
                                    }
                                    // Descontar stock
                                    _savedList[originalIndex]
                                        ['stock_quantity'] = available - useQty;
                                    ctrl.text = '0';
                                    // Actualizar lista filtrada para reflejar nuevo disponible
                                    setState(() {});
                                  },
                                  child: const Text('Reparar artículo'),
                                ),
                              )
                            ],
                          ),
                        );
                      }),
                    ),
                  ]
                ],
              ),
            ),
            Step(
              title: const Text('Resumen a reparar'),
              isActive: _currentStep >= 1,
              state: _currentStep == 1 ? StepState.indexed : StepState.disabled,
              content: _repairList.isEmpty
                  ? const Text('No hay artículos seleccionados para reparar')
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: List.generate(_repairList.length, (i) {
                        final e = _repairList[i];
                        final a = e['article'];
                        final name = (a is Map)
                            ? (a['short_desc']?.toString() ?? '')
                            : '';
                        final qty = e['quantity'];
                        final loc =
                            (e['location_inner'] as Map?)?['name'] ?? '';
                        final providers = (a is Map && a['providers'] is List)
                            ? List<Map<String, dynamic>>.from(a['providers'])
                            : <Map<String, dynamic>>[];
                        var selectedProv = _selectedProviderByRepairIndex[i];
                        // Reset value if it doesn't exist in current providers (type-safe compare)
                        if (selectedProv != null &&
                            !providers.any((p) =>
                                (p['LIFNR']?.toString() ?? '') ==
                                selectedProv.toString())) {
                          selectedProv = null;
                        }
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                Text('Ubicación: $loc'),
                                Text('Cantidad a reparar: $qty'),
                                const SizedBox(height: 8),
                                SelectComponent(
                                  items: itemsPRoviders(),
                                  label: 'Proveedor',
                                  value: selectedProv,
                                  onChanged: (v) => setState(() =>
                                      _selectedProviderByRepairIndex[i] = v),
                                  validator: (v) =>
                                      v == null ? 'Requerido' : null,
                                )
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
            ),
          ],
        ),
      ],
      goBack: true,
      codeTitle: 'Expediciones SGA',
      listWidgetBaseAppBar: [],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
