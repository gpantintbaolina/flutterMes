import 'package:dio/dio.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaPicking extends StatefulWidget {
  const SgaPicking({
    super.key,
  });

  @override
  State<SgaPicking> createState() => _SgaLocationFormState();
}

class _SgaLocationFormState extends State<SgaPicking> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Selector desde API
  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  dynamic _selectedOption;

  // Datos guardados por almacén
  // ignore: unused_field
  List<Map<String, dynamic>>? _savedByWarehouse;
  List<Map<String, dynamic>> _savedList = [];
  final Map<int, TextEditingController> _rowControllers = {};
  final Map<int, TextEditingController> _descRowControllers = {};
  String _articleSearchQuery = '';
  // Búsqueda de artículos
  final TextEditingController _articleSearchController =
      TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  Timer? _debounce;
  int _currentStep = 0;
  String _movementType = 'traslado';
  dynamic _step1Warehouse;
  dynamic _locationInner;
  final List<Map<String, dynamic>> _pickedItems = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // setState(() {
      //   _qtyController.text = widget.amountArticles.toString();
      // });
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

  List<DropdownMenuItem> _buildItemsInner(List opts) {
    final inners = opts
        .where((o) => o['id'] == _step1Warehouse)
        .map((o) {
          if (o is Map) {
            final locations = o['locations_into_warehouse'] ?? [];
            return locations;
          }
          return [];
        })
        .expand((e) => e)
        .toList();
    return inners.map((o) {
      if (o is Map) {
        final val = o['id'];
        final label = o['name'];
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
  }

  handleSubmit() async {
    // Lógica para enviar el formulario

    // final FormData form =
    final dictionaryForm = {
      'traslado': FormData.fromMap({
        'id_warehouse_to': _step1Warehouse,
        'id_warehouse_from': _selectedOption,
        'vehicle_plate': _plateController.text.trim(),
        'datetime': _dateController.text.trim(),
        'articles': _pickedItems
            .map((e) => {
                  'id': (e as Map)['article_id'],
                  'quantity': (e as Map)['quantity'] ?? 0,
                  'location_inner_id': (e as Map)['location_inner_id'],
                })
            .toList(),
        'status_id': 1,
        'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
      }),
      'traslado_interno': FormData.fromMap({
        'id_warehouse_from': _step1Warehouse,
        'id_warehouse_to': _step1Warehouse,
        'id_location_inner_to': _locationInner,
        'articles': _pickedItems
            .map((e) => {
                  'id': (e as Map)['article_id'],
                  'quantity': (e as Map)['quantity'] ?? 0,
                  'location_inner_id': (e as Map)['location_inner_id'],
                })
            .toList(),
        'status_id': 1,
        'datetime': DateTime.now().toIso8601String(),
        'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
      })
    };
    final dictionaryPath = {
      'traslado': 'api/v1/sga/articles/transfers/create/moving/articles',
      'traslado_interno':
          'api/v1/sga/articles/transfers/create/moving/articles/inner',
    };
    final form = dictionaryForm[_movementType];
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: dictionaryPath[_movementType], // ajustar si aplica
        jsonData: form,
      );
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

  handleArticlesFetch(v, {String? query}) async {
    setState(() {
      _articleSearchQuery = query ?? '';
    });
    try {
      final endpoint =
          'api/v1/sga/warehouses/stocks/article/stock/$query/warehouse/$v';
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: endpoint,
        loader: true,
      );
      final List<dynamic> data = res['data'];
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(data).map((e) {
          return {
            ...e,
            'stock_quantity_from_q': e['stock_quantity'] ?? 0,
          };
        }).toList();
        setState(() {
          _pickedItems.clear();
          _savedByWarehouse = list;
          _savedList = list;
          _rowControllers.clear();
          _descRowControllers.clear();
          for (int i = 0; i < _savedList.length; i++) {
            final s = int.tryParse('${_savedList[i]['stock_quantity']}') ?? 0;
            _rowControllers[i] = TextEditingController(text: s.toString());
            _descRowControllers[i] = TextEditingController();
          }
        });
      }
    } on DioException catch (e) {
      if (mounted && e.response!.statusCode == 404) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(DioException(
              requestOptions: RequestOptions(path: ''),
              message: 'No se encontraron artículos'))),
        );
      }
    }
  }

  void _onArticleSearchChanged(String v) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (_selectedOption != null) {
        handleArticlesFetch(_selectedOption, query: v.trim());
      }
    });
  }

  void _onArticleSearchChangedLocal(String v) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      setState(() {
        _savedList = _savedByWarehouse!
            .where((e) {
              final article = e['article'];
              final name = (article is Map)
                  ? (article['short_desc']?.toString() ?? '')
                  : '';
              return name.toLowerCase().contains(v.trim().toLowerCase());
            })
            .map((e) => e)
            .toList();
      });
    });
  }

  @override
  void dispose() {
    _articleSearchController.dispose();
    _dateController.dispose();
    _plateController.dispose();
    for (final c in _rowControllers.values) {
      c.dispose();
    }
    for (final c in _descRowControllers.values) {
      c.dispose();
    }
    _debounce?.cancel();
    super.dispose();
  }

  handleGetArticlesByWarehouseAndLocation() async {
    try {
      final endpoint = 'api/v1/sga/warehouses/stocks/articles/$_step1Warehouse';
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: endpoint,
        loader: true,
      );
      final List<dynamic> data = res['data'];
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(data)
            .where((e) => e['location_inner_id'] != _locationInner)
            .map((e) {
          return {
            ...e,
            'stock_quantity_from_q': e['stock_quantity'] ?? 0,
          };
        }).toList();
        setState(() {
          _pickedItems.clear();
          _savedByWarehouse = list;
          _savedList = list;
          _rowControllers.clear();
          _descRowControllers.clear();
          for (int i = 0; i < _savedList.length; i++) {
            final s = int.tryParse('${_savedList[i]['stock_quantity']}') ?? 0;
            _rowControllers[i] = TextEditingController(text: s.toString());
            _descRowControllers[i] = TextEditingController();
          }
        });
      }
    } on DioException catch (e) {
      if (mounted && e.response!.statusCode == 404) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(DioException(
              requestOptions: RequestOptions(path: ''),
              message: 'No se encontraron artículos'))),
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
          onStepContinue: () async {
            if (_currentStep == 0) {
              if (_movementType == 'traslado') {
                if (_dateController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    snackBarFinalError('Seleccione fecha estimada de envío'),
                  );
                  return;
                }
                if (_step1Warehouse == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    snackBarFinalError('Seleccione almacén de traslado'),
                  );
                  return;
                }
              }
              if (_movementType == 'traslado_interno') {
                if (_step1Warehouse == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    snackBarFinalError('Seleccione almacén origen'),
                  );
                  return;
                }
                if (_locationInner == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    snackBarFinalError('Seleccione ubicación destino interna'),
                  );
                  return;
                }
                await handleGetArticlesByWarehouseAndLocation();
              }
              setState(() => _currentStep = 1);
            } else if (_currentStep == 1) {
              if (_pickedItems.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  snackBarFinalError('Debe recoger al menos un artículo'),
                );
                return;
              }
              setState(() => _currentStep = 2);
            } else if (_currentStep == 2) {
              handleSubmit();
            }
          },
          onStepCancel: () {
            if (_currentStep == 0) {
              Navigator.of(context).maybePop();
            } else {
              setState(() => _currentStep -= 1);
            }
          },
          steps: [
            Step(
              title: const Text('Tipo movimiento'),
              isActive: _currentStep >= 0,
              state: _currentStep > 0 ? StepState.complete : StepState.indexed,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Seleccione tipo de movimiento'),
                  RadioListTile<String>(
                    title: const Text('Traslado a otro almacén'),
                    value: 'traslado',
                    groupValue: _movementType,
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _movementType = v);
                    },
                  ),
                  RadioListTile<String>(
                    title: const Text('Traslado dentro del mismo almacén'),
                    value: 'traslado_interno',
                    groupValue: _movementType,
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _movementType = v);
                    },
                  ),
                  RadioListTile<String>(
                    title: const Text('Consumo (deshabilitado)'),
                    value: 'consumo',
                    groupValue: _movementType,
                    onChanged: null,
                  ),
                  if (_movementType == 'traslado_interno') ...[
                    const SizedBox(height: 12),
                    _loadingOptions
                        ? const LinearProgressIndicator()
                        : SelectComponent(
                            label: 'Almacén origen *',
                            items: _buildItems(_apiOptions),
                            value: _step1Warehouse,
                            onChanged: (v) {
                              setState(() {
                                _locationInner = null;
                                _step1Warehouse = v;
                                _pickedItems.clear();
                                _selectedOption = null;
                                _savedList = [];
                                // if (_selectedOption == _step1Warehouse) {
                                //   _selectedOption = null;
                                //   _savedList = [];
                                //   _pickedItems.clear();
                                // }
                              });
                            },
                          ),
                    const SizedBox(height: 12),
                    _loadingOptions && _step1Warehouse == null
                        ? SizedBox.shrink()
                        : SelectComponent(
                            label: 'Ubicación destino interna',
                            items: _buildItemsInner(_apiOptions),
                            value: _locationInner,
                            onChanged: (v) {
                              setState(() {
                                _locationInner = v;
                                if (_selectedOption == _locationInner) {
                                  _selectedOption = null;
                                  _savedList = [];
                                  _pickedItems.clear();
                                }
                              });
                            },
                          ),
                  ],
                  if (_movementType == 'traslado') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _dateController,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Fecha estimada de envío *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onTap: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: now,
                          firstDate: now,
                          lastDate: DateTime(now.year + 2),
                        );
                        if (picked != null) {
                          _dateController.text =
                              picked.toIso8601String().split('T').first;
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _plateController,
                      decoration: const InputDecoration(
                        labelText: 'Matrícula del vehículo',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _loadingOptions
                        ? const LinearProgressIndicator()
                        : SelectComponent(
                            label: 'Almacén que recibe el traslado *',
                            items: _buildItems(_apiOptions),
                            value: _step1Warehouse,
                            onChanged: (v) {
                              setState(() {
                                _step1Warehouse = v;
                                if (_selectedOption == _step1Warehouse) {
                                  _selectedOption = null;
                                  _savedList = [];
                                  _pickedItems.clear();
                                }
                              });
                            },
                          ),
                  ],
                ],
              ),
            ),
            Step(
              title: const Text('Picking artículos'),
              isActive: _currentStep >= 1,
              state: _currentStep > 1
                  ? StepState.complete
                  : (_pickedItems.isNotEmpty
                      ? StepState.editing
                      : StepState.indexed),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _loadingOptions
                      ? const LinearProgressIndicator()
                      : Column(
                          children: [
                            _movementType == 'traslado'
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      SelectComponent(
                                        label: 'Seleccionar almacén origen',
                                        items:
                                            _buildItems(_apiOptions.where((o) {
                                          if (_step1Warehouse == null)
                                            return true;
                                          if (o is Map) {
                                            final id = o['id'] ??
                                                o['value'] ??
                                                o['code'] ??
                                                o;
                                            return id != _step1Warehouse;
                                          }
                                          return o != _step1Warehouse;
                                        }).toList()),
                                        value: _selectedOption,
                                        onChanged: (v) async {
                                          setState(() {
                                            _selectedOption = v;
                                          });
                                          if (v != null &&
                                              _articleSearchQuery.isNotEmpty) {
                                            handleArticlesFetch(v,
                                                query: _articleSearchQuery);
                                          }
                                        },
                                        validator: (v) =>
                                            v == null ? 'Requerido' : null,
                                      ),
                                      const SizedBox(height: 12),
                                      if (_selectedOption != null)
                                        TextField(
                                          controller: _articleSearchController,
                                          decoration: const InputDecoration(
                                            labelText: 'Buscar artículo',
                                            border: OutlineInputBorder(),
                                            isDense: true,
                                          ),
                                          onChanged: _onArticleSearchChanged,
                                        ),
                                    ],
                                  )
                                : SizedBox.shrink(),
                            _movementType == 'traslado_interno'
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      TextField(
                                        controller: _articleSearchController,
                                        decoration: const InputDecoration(
                                          labelText: 'Buscar artículo',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                        onChanged: _onArticleSearchChangedLocal,
                                      ),
                                    ],
                                  )
                                : SizedBox.shrink(),
                          ],
                        ),
                  const SizedBox(height: 12),
                  if (_savedList.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Artículos disponibles'),
                        const SizedBox(height: 8),
                        Column(
                          children: List.generate(_savedList.length, (i) {
                            final item = _savedList[i];
                            final article = item['article'];
                            final name = (article is Map)
                                ? (article['short_desc']?.toString() ?? '')
                                : '';
                            final saved =
                                int.tryParse('${item['stock_quantity']}') ?? 0;
                            final ctrl = _rowControllers[i] ??
                                TextEditingController(text: saved.toString());
                            _rowControllers[i] = ctrl;
                            final descCtrl = _descRowControllers[i] ??
                                TextEditingController();
                            _descRowControllers[i] = descCtrl;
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
                                                    fontWeight:
                                                        FontWeight.bold)),
                                            const SizedBox(height: 12),
                                            Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.start,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Ubicación interna: ',
                                                ),
                                                Text(
                                                    '${item['location_inner']?['name']}'),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                                'Disponible: ${item['stock_quantity']}'),
                                          ],
                                        ),
                                      ),
                                      SizedBox(
                                        width: 100,
                                        child: TextField(
                                          controller: ctrl,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly
                                          ],
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            border: OutlineInputBorder(),
                                          ),
                                          onChanged: (v) {
                                            final n = int.tryParse(v);
                                            if (n != null && n > saved) {
                                              ctrl.text = saved.toString();
                                              ctrl.selection =
                                                  TextSelection.fromPosition(
                                                TextPosition(
                                                    offset: ctrl.text.length),
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        onPressed: () {
                                          final qty =
                                              int.tryParse(ctrl.text) ?? 0;
                                          if (qty <= 0) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              snackBarFinalError(
                                                  'Cantidad inválida'),
                                            );
                                            return;
                                          }
                                          final articleId = (article is Map)
                                              ? article['id']
                                              : null;
                                          final existingIndex =
                                              _pickedItems.indexWhere((e) =>
                                                  e['article_id'] == articleId);
                                          setState(() {
                                            if (existingIndex >= 0) {
                                              _pickedItems[existingIndex]
                                                  ['quantity'] = qty;
                                            } else {
                                              _pickedItems.add({
                                                'article_id': articleId,
                                                'name': name,
                                                'quantity': qty,
                                                'warehouse_id': _selectedOption,
                                                'stock_quantity_from_q': item[
                                                    'stock_quantity_from_q'],
                                                'location_inner_id':
                                                    item['location_inner_id'],
                                              });
                                            }
                                            // Descontar de disponible local
                                            final newAvailable = saved - qty;
                                            item['stock_quantity'] =
                                                newAvailable < 0
                                                    ? 0
                                                    : newAvailable;
                                            ctrl.text = item['stock_quantity']
                                                .toString();
                                          });
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            snackBarFinalSuccessful(
                                                'Artículo agregado (disponible actualizado)'),
                                          );
                                        },
                                        child: const Text('Recoger'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Step(
              title: const Text('Resumen'),
              isActive: _currentStep >= 2,
              state: _currentStep == 2 ? StepState.editing : StepState.indexed,
              content: _pickedItems.isEmpty
                  ? const Text('No hay artículos recogidos')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _movementType == 'traslado'
                            ? Text(
                                'Almacén traslado: ${_apiOptions.firstWhere((o) {
                                      final id = (o is Map)
                                          ? (o['id'] ??
                                              o['value'] ??
                                              o['code'] ??
                                              o)
                                          : o;
                                      return id == _step1Warehouse;
                                    }, orElse: () => {
                                          'name': _step1Warehouse
                                        })['name'] ?? _step1Warehouse}')
                            : SizedBox.shrink(),
                        // _movementType == 'traslado_interno'
                        //     ? Text(
                        //         'Ubicación destino interna: ${_apiOptions.firstWhere((o) {
                        //         final id = o['id'];
                        //         return id == _locationInner;
                        //       })['name']}')
                        //     : SizedBox.shrink(),
                        const SizedBox(height: 8),
                        Text('Artículos distintos: ${_pickedItems.length}'),
                        Text(
                            'Total unidades: ${_pickedItems.fold<int>(0, (p, e) => p + (e['quantity'] as int))}'),
                        const SizedBox(height: 12),
                        ..._pickedItems.map((e) => ListTile(
                              dense: true,
                              title: Text(e['name'] ?? ''),
                              subtitle: Text(
                                  'ID: ${e['article_id']} | Cantidad: ${e['quantity']}'),
                              trailing: TextButton(
                                onPressed: () {
                                  setState(() {
                                    try {
                                      final int qty = (e['quantity'] as int);
                                      final whId = e['warehouse_id'];
                                      if (_selectedOption == whId) {
                                        final idx = _savedList.indexWhere((it) {
                                          final a = it['article'];
                                          final id =
                                              (a is Map) ? a['id'] : null;
                                          return id == e['article_id'];
                                        });
                                        if (idx >= 0) {
                                          final current = int.tryParse(
                                                  '${_savedList[idx]['stock_quantity']}') ??
                                              0;
                                          final newVal = current + qty;
                                          _savedList[idx]['stock_quantity'] =
                                              newVal;
                                          final c = _rowControllers[idx];
                                          if (c != null)
                                            c.text = newVal.toString();
                                        }
                                      }
                                      _pickedItems.removeWhere((x) =>
                                          x['article_id'] == e['article_id'] &&
                                          x['warehouse_id'] == whId);
                                    } catch (_) {}
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    snackBarFinalSuccessful(
                                        'Artículo removido'),
                                  );
                                },
                                child: const Text('Quitar'),
                              ),
                            )),
                      ],
                    ),
            ),
          ],
        ),
      ],
      goBack: true,
      codeTitle: 'Picking SGA',
      listWidgetBaseAppBar: [],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
