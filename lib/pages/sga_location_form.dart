import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaLocationForm extends StatefulWidget {
  const SgaLocationForm({
    super.key,
  });

  @override
  State<SgaLocationForm> createState() => _SgaLocationFormState();
}

class _SgaLocationFormState extends State<SgaLocationForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  int _currentStep = 0;

  bool _loadingOptions = false;
  List<dynamic> _warehouses = [];
  dynamic _selectedWarehouse;

  List<dynamic> _stocks = [];
  bool _loadingStocks = false;
  Map<int, int> _selectedQuantities = {}; // stock id -> quantity
  String _searchQuery = ''; // Para búsqueda en paso 2

  // Controllers para paso 2 (cantidad por artículo)
  final Map<int, TextEditingController> _step2QtyControllers = {};

  // Controllers para paso 3 (guardar por artículo)
  final Map<int, TextEditingController> _rowControllers = {};
  final Map<int, TextEditingController> _descRowControllers = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouses();
    });
  }

  @override
  void dispose() {
    for (final c in _step2QtyControllers.values) {
      c.dispose();
    }
    for (final c in _rowControllers.values) {
      c.dispose();
    }
    for (final c in _descRowControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchWarehouses() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list',
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      setState(() {
        _warehouses = data;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar los almacenes'),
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

  Future<void> _fetchStocks(int warehouseId) async {
    setState(() => _loadingStocks = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/location/stocks/reception/$warehouseId',
      );
      final data = (res is Map && res['success'] == true && res['data'] is List)
          ? res['data']
          : [];
      setState(() {
        _stocks = data;
        _selectedQuantities = {};
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar los stocks'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingStocks = false);
    }
  }

  handleSubmit({
    required String quantity,
    required String description,
    required int warehouseId,
    required Map<String, dynamic> stock,
    required List<dynamic> listapioptions,
    required num saved,
    String? height,
    String? depth,
    String? width,
    String? weight,
    String? objectCondition,
  }) async {
    try {
      final quantityInt = int.parse(quantity.trim());
      final payload = {
        'reception_id': stock['reception_id'],
        'warehouse_id': warehouseId,
        'quantity': quantityInt,
        'article_location': description.trim(),
        'stock_id': stock['id'],
        'object_condition': objectCondition,
        'internal_location': jsonEncode(listapioptions.map((o) {
          return o['id'];
        }).toList()),
      };
      if (height != null) payload['height'] = height;
      if (depth != null) payload['depth'] = depth;
      if (width != null) payload['width'] = width;
      if (weight != null) payload['weight'] = weight;

      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/locationsv2/store-direct',
        jsonData: FormData.fromMap(payload),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Formulario enviado correctamente'),
        );
      }

      // Descontar la cantidad ingresada del listado actual
      setState(() {
        final stockId = stock['id'] as int;
        final newSaved = saved - quantityInt;
        _rowControllers[stockId]?.text = newSaved.toString();
        // Actualizar la cantidad seleccionada
        if (newSaved <= 0) {
          _selectedQuantities.remove(stockId);
        } else {
          _selectedQuantities[stockId] = newSaved.toInt();
        }
        // Actualizar stock_quantity en _stocks
        final idx = _stocks.indexWhere((s) => s['id'] == stockId);
        if (idx != -1 && _stocks[idx] is Map) {
          _stocks[idx]['stock_quantity'] =
              (_stocks[idx]['stock_quantity'] ?? 0) - quantityInt;
        }
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  Step _buildStep1() {
    return Step(
      title: const Text('Seleccionar almacén'),
      isActive: _currentStep == 0,
      content: _loadingOptions
          ? const LinearProgressIndicator()
          : SelectComponent(
              label: 'Seleccionar el almacén',
              items: _buildItems(_warehouses),
              value: _selectedWarehouse,
              onChanged: (v) {
                setState(() {
                  _selectedWarehouse = v;
                  _stocks = [];
                  _selectedQuantities = {};
                  _step2QtyControllers.clear();
                  _rowControllers.clear();
                  _descRowControllers.clear();
                  _fetchStocks(v);
                  _currentStep = 1;
                });
              },
            ),
    );
  }

  Step _buildStep2() {
    return Step(
      title: const Text('Seleccionar artículos'),
      isActive: _currentStep == 1,
      content: Column(
        children: [
          if (!_loadingStocks && _stocks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Buscar artículo',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ),
          if (_loadingStocks)
            const LinearProgressIndicator()
          else if (_stocks.isEmpty)
            const Text('No hay stocks disponibles')
          else
            ..._stocks.where((stock) {
              if (_searchQuery.isEmpty) return true;
              final article = stock['article'] as Map?;
              final shortDesc =
                  (article?['short_desc']?.toString() ?? '').toLowerCase();
              return shortDesc.contains(_searchQuery.toLowerCase());
            }).map((stock) {
              final stockId = stock['id'] as int;
              final article = stock['article'] as Map?;
              final warehouse = stock['warehouse'] as Map?;
              final stockQty = stock['stock_quantity'] as int?;
              final shortDesc = article?['short_desc']?.toString() ?? '';
              final whName = warehouse?['name']?.toString() ?? '';
              return Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(shortDesc,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('Stock disponible: $stockQty'),
                    Text('Almacén: $whName'),
                    const SizedBox(height: 8),
                    Builder(builder: (_) {
                      final qtyCtrl = _step2QtyControllers[stockId] ??
                          TextEditingController(
                              text: _selectedQuantities[stockId]?.toString() ??
                                  '');
                      _step2QtyControllers[stockId] = qtyCtrl;
                      return TextFormField(
                        controller: qtyCtrl,
                        decoration: InputDecoration(
                          labelText: 'Cantidad',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() {
                              _selectedQuantities.remove(stockId);
                              qtyCtrl.clear();
                            }),
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (v) {
                          final qty = int.tryParse(v);
                          if (qty == null || qty <= 0) {
                            _selectedQuantities.remove(stockId);
                          } else if (qty > (stockQty ?? 0)) {
                            final max = stockQty ?? 0;
                            qtyCtrl.text = max.toString();
                            qtyCtrl.selection = TextSelection.fromPosition(
                              TextPosition(offset: qtyCtrl.text.length),
                            );
                            _selectedQuantities[stockId] = max;
                          } else {
                            _selectedQuantities[stockId] = qty;
                          }
                          setState(() {});
                        },
                      );
                    }),
                  ],
                ),
              );
            }),
          if (_selectedQuantities.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                  '${_selectedQuantities.length} artículo(s) seleccionado(s)',
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.primary)),
            ),
        ],
      ),
    );
  }

  Step _buildStep3() {
    // Obtener ubicaciones internas del almacén seleccionado (location_types_id == 1)
    final listapioptions = _warehouses
        .where((o) => o['id'] == _selectedWarehouse)
        .map((o) => o['locations_into_warehouse'])
        .where((x) => x != null)
        .expand((x) => x is List ? x : [x])
        .where((y) => y['location_types_id'] == 1)
        .toList();

    // Solo los stocks seleccionados en el paso 2
    final selectedStocks = _stocks.where((s) {
      final stockId = s['id'] as int;
      return _selectedQuantities.containsKey(stockId);
    }).toList();

    return Step(
      title: const Text('Guardar artículos'),
      isActive: _currentStep == 2,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (selectedStocks.isEmpty)
            const Text('No hay artículos seleccionados')
          else
            ...selectedStocks.map((stock) {
              final stockId = stock['id'] as int;
              final article = stock['article'] as Map?;
              final shortDesc = article?['short_desc']?.toString() ?? '';
              final saved = _selectedQuantities[stockId] ?? 0;

              final ctrl = _rowControllers[stockId] ??
                  TextEditingController(text: saved.toString());
              _rowControllers[stockId] = ctrl;
              // Sincronizar con la cantidad del paso 2
              if (ctrl.text != saved.toString()) {
                ctrl.text = saved.toString();
              }

              final descCtrl =
                  _descRowControllers[stockId] ?? TextEditingController();
              _descRowControllers[stockId] = descCtrl;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(shortDesc,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              Text('Disponible: $saved'),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 100,
                          child: TextField(
                            controller: ctrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            decoration: const InputDecoration(
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              final n = int.tryParse(v);
                              if (n != null && n > saved) {
                                ctrl.text = saved.toString();
                                ctrl.selection = TextSelection.fromPosition(
                                  TextPosition(offset: ctrl.text.length),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () async {
                            final result = await showModalBottomSheet<
                                Map<String, dynamic>>(
                              context: context,
                              isScrollControlled: true,
                              builder: (ctx) {
                                final heightCtrl = TextEditingController();
                                final widthCtrl = TextEditingController();
                                final weightCtrl = TextEditingController();
                                final depthCtrl = TextEditingController();
                                String? objectConditionSheet = 'BOX';

                                return StatefulBuilder(
                                    builder: (context, setInnerState) {
                                  return SafeArea(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        bottom: MediaQuery.of(ctx)
                                            .viewInsets
                                            .bottom,
                                        left: 16,
                                        right: 16,
                                        top: 0,
                                      ),
                                      child: SingleChildScrollView(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            const Text('Dimensiones',
                                                style: TextStyle(
                                                    fontWeight:
                                                        FontWeight.bold)),
                                            const Text(
                                                'Ingrese las dimensiones de un artículo(s)'),
                                            const SizedBox(height: 16),
                                            // Center(
                                            //   child: Text(
                                            //     '¿El artículo(s) es frágil o tiene superficie irregular?',
                                            //     textAlign: TextAlign.center,
                                            //     style: const TextStyle(
                                            //         fontWeight:
                                            //             FontWeight.bold),
                                            //   ),
                                            // ),
                                            // const SizedBox(height: 16),
                                            // Column(
                                            //   children: [
                                            //     RadioListTile<String>(
                                            //       title: const Text(
                                            //           'Si, es frágil o irregular'),
                                            //       value: 'IRREGULAR',
                                            //       groupValue:
                                            //           objectConditionSheet,
                                            //       onChanged: 1 == 1
                                            //           ? null
                                            //           : (v) {
                                            //               setInnerState(() {
                                            //                 objectConditionSheet =
                                            //                     v;
                                            //               });
                                            //             },
                                            //     ),
                                            //     RadioListTile<String>(
                                            //       title: const Text(
                                            //           'No, es un objeto normal'),
                                            //       value: 'BOX',
                                            //       groupValue:
                                            //           objectConditionSheet,
                                            //       onChanged: (v) {
                                            //         setInnerState(() {
                                            //           objectConditionSheet = v;
                                            //         });
                                            //       },
                                            //     ),
                                            //   ],
                                            // ),
                                            const SizedBox(height: 12),
                                            TextField(
                                              controller: heightCtrl,
                                              autofocus: true,
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                  decimal: true),
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .allow(RegExp(r'[0-9.,]'))
                                              ],
                                              decoration: const InputDecoration(
                                                  labelText: 'Altura (cm)',
                                                  border: OutlineInputBorder(),
                                                  isDense: true),
                                            ),
                                            const SizedBox(height: 12),
                                            TextField(
                                              controller: depthCtrl,
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                  decimal: true),
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .allow(RegExp(r'[0-9.,]'))
                                              ],
                                              decoration: const InputDecoration(
                                                  labelText: 'Profundidad (cm)',
                                                  border: OutlineInputBorder(),
                                                  isDense: true),
                                            ),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: widthCtrl,
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                  decimal: true),
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .allow(RegExp(r'[0-9.,]'))
                                              ],
                                              decoration: const InputDecoration(
                                                  labelText: 'Ancho (cm)',
                                                  border: OutlineInputBorder(),
                                                  isDense: true),
                                            ),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: weightCtrl,
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                  decimal: true),
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .allow(RegExp(r'[0-9.,]'))
                                              ],
                                              decoration: const InputDecoration(
                                                  labelText: 'Peso (Kg)',
                                                  border: OutlineInputBorder(),
                                                  isDense: true),
                                            ),
                                            const SizedBox(height: 12),
                                            ElevatedButton(
                                              onPressed: () {
                                                String h =
                                                    heightCtrl.text.trim();
                                                String w =
                                                    widthCtrl.text.trim();
                                                String p =
                                                    weightCtrl.text.trim();
                                                String d =
                                                    depthCtrl.text.trim();
                                                if (h.isEmpty ||
                                                    w.isEmpty ||
                                                    d.isEmpty ||
                                                    p.isEmpty) {
                                                  ScaffoldMessenger.of(ctx)
                                                      .showSnackBar(const SnackBar(
                                                          content: Text(
                                                              'Altura, ancho, profundidad y peso son requeridos')));
                                                  return;
                                                }
                                                if (objectConditionSheet ==
                                                        null ||
                                                    objectConditionSheet!
                                                        .isEmpty) {
                                                  ScaffoldMessenger.of(ctx)
                                                      .showSnackBar(
                                                    const SnackBar(
                                                        content: Text(
                                                            'Seleccione si es frágil o superficie irregular')),
                                                  );
                                                  return;
                                                }
                                                Navigator.of(ctx).pop({
                                                  'height': h,
                                                  'width': w,
                                                  'weight': p,
                                                  'depth': d,
                                                  'object_condition':
                                                      objectConditionSheet,
                                                });
                                              },
                                              child: const Text('Enviar'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                });
                              },
                            );

                            if (result == null) return;
                            handleSubmit(
                              quantity: ctrl.text,
                              description: descCtrl.text,
                              warehouseId: _selectedWarehouse,
                              saved: saved,
                              stock: stock,
                              height: result['height'],
                              width: result['width'],
                              weight: result['weight'],
                              depth: result['depth'],
                              objectCondition: result['object_condition'],
                              listapioptions: listapioptions,
                            );
                          },
                          child: const Text('Guardar'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Descripción donde se ubica',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        Stepper(
          physics: NeverScrollableScrollPhysics(),
          currentStep: _currentStep,
          onStepContinue: () {
            if (_currentStep < 2) {
              setState(() => _currentStep += 1);
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) {
              setState(() => _currentStep -= 1);
            }
          },
          steps: [
            _buildStep1(),
            _buildStep2(),
            _buildStep3(),
          ],
          controlsBuilder: (context, details) {
            return Row(
              children: [
                if (details.stepIndex < 2)
                  ElevatedButton(
                    onPressed: (details.stepIndex == 0 ||
                            _selectedQuantities.isNotEmpty)
                        ? details.onStepContinue
                        : null,
                    child: const Text('Siguiente'),
                  ),
                if (details.stepIndex > 0)
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: const Text('Anterior'),
                  ),
              ],
            );
          },
        ),
      ],
      goBack: true,
      codeTitle: 'Ubicaciones SGA',
      listWidgetBaseAppBar: [],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
