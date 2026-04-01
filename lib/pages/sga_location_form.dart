import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/interfaces_frontend/incidets_sga.dart';
import 'package:flutter_application_1/components/qr_scanner_component.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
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
  // Selector desde API
  bool loadingOptions = false;
  List<dynamic> _apiOptions = [];

  // Datos guardados por almacén
  // ignore: unused_field
  List<Map<String, dynamic>>? _savedByWarehouse;
  List<Map<String, dynamic>> _savedList = [];
  final Map<int, TextEditingController> _rowControllers = {};
  final Map<int, TextEditingController> _descRowControllers = {};

  List<IncidetsSga> incidentsSgaList = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchOptions();
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _fetchOptions() async {
    setState(() => loadingOptions = true);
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
      if (mounted) setState(() => loadingOptions = false);
    }
  }

  handleSubmit(
      {required String quantity,
      required String description,
      required dynamic receptionId,
      required int warehouseId,
      required IncidetsSga item,
      required List<dynamic> listapioptions,
      required num saved,
      String? height,
      String? depth,
      String? width,
      String? weight,
      String? objectCondition}) async {
    // Lógica para enviar el formulario
    try {
      final quantityInt = int.parse(quantity.trim());
      final payload = {
        // 'reception_id': widget.idForm,
        'reception_id': receptionId,
        'warehouse_id': warehouseId,
        'quantity': quantityInt,
        'article_location': description.trim(),
        'id_incident': item.id,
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
        urlPath: 'api/v1/sga/locationsv2', // ajustar si aplica
        jsonData: FormData.fromMap(payload),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Formulario enviado correctamente'),
        );
      }

      // Descontar la cantidad ingresada del listado actual
      setState(() {
        final newSaved = saved - quantityInt;
        _rowControllers[item.id]?.text = newSaved.toString();
        // También actualizar en la lista de incidentes si es necesario
        final index = incidentsSgaList.indexWhere((inc) => inc.id == item.id);
        if (index != -1) {
          incidentsSgaList[index] = IncidetsSga(
            id: item.id,
            currentTotal: newSaved,
            extraData: item.extraData,
          );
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

  handleArticlesFetch(v) async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/receptionsv2/savedByWarehouse/${v.toString()}',
        loader: true,
      );
      final List<dynamic> data = res['data'];
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(data);
        setState(() {
          _savedByWarehouse = list;
          _savedList = list;
          _rowControllers.clear();
          _descRowControllers.clear();
          for (int i = 0; i < _savedList.length; i++) {
            final s = int.tryParse('${_savedList[i]['saved']}') ?? 0;
            _rowControllers[i] = TextEditingController(text: s.toString());
            _descRowControllers[i] = TextEditingController();
          }
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      widgetList: [
        QrScannerComponent(
          // debugIncidentId: 10,
          onIncidentsScanned: (incidents) {
            print('incidents: $incidents');
            setState(() {
              incidentsSgaList = incidents;
            });
          },
        ),
        const SizedBox(height: 12),
        // Selector cargado desde API
        // loadingOptions
        //     ? const Padding(
        //         padding: EdgeInsets.symmetric(vertical: 8.0),
        //         child: LinearProgressIndicator(),
        //       )
        //     : Column(
        //         crossAxisAlignment: CrossAxisAlignment.stretch,
        //         children: [
        //           SelectComponent(
        //             label: 'Seleccionar un almacén',
        //             items: _buildItems(_apiOptions),
        //             value: _selectedOption,
        //             onChanged: (v) async {
        //               setState(() {
        //                 _selectedOption = v;
        //                 _selectedInternalOption = null;
        //                 final sel = _apiOptions.firstWhere(
        //                   (o) {
        //                     if (o is Map) {
        //                       final val =
        //                           o['id'] ?? o['value'] ?? o['code'] ?? o;
        //                       return val == v;
        //                     }
        //                     return o == v;
        //                   },
        //                   orElse: () => null,
        //                 );
        //                 _internalOptions = (sel is Map &&
        //                         sel['locations_into_warehouse'] is List)
        //                     ? List<dynamic>.from(
        //                         sel['locations_into_warehouse'])
        //                     : [];
        //                 handleArticlesFetch(v);
        //               });
        //             },
        //             validator: (v) => v == null ? 'Requerido' : null,
        //           ),
        //           // const SizedBox(height: 12),
        //           // SelectComponent(
        //           //   label: 'Ubicación interna',
        //           //   items: _buildItems(_internalOptions),
        //           //   value: _selectedInternalOption,
        //           //   onChanged: (v) =>
        //           //       setState(() => _selectedInternalOption = v),
        //           //   validator: (v) => v == null ? 'Requerido' : null,
        //           // ),
        //         ],
        //       ),
        const SizedBox(height: 12),
        if (incidentsSgaList.isNotEmpty) ...[
          const Text('Artículos guardados en almacén'),
          const SizedBox(height: 8),
          Column(
            children: List.generate(incidentsSgaList.length, (i) {
              final item = incidentsSgaList[i];
              final article = item.extraData['reception']['article'];
              final warehouseId =
                  item.extraData['reception']['warehouse_current_id'];
              final name = (article is Map)
                  ? (article['short_desc']?.toString() ?? '')
                  : '';
              final saved = item.currentTotal ?? 0;
              final listapioptions = _apiOptions
                  .firstWhere(
                      (o) => o['id'] == warehouseId)['locations_into_warehouse']
                  .where((loc) => loc['location_types_id'] == 1)
                  .toList();

              print('listapioptions: $listapioptions');
              final ctrl = _rowControllers[i] ??
                  TextEditingController(text: saved.toString());
              _rowControllers[i] = ctrl;
              final descCtrl = TextEditingController();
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
                              Text(name,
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
                            // final n = int.tryParse(ctrl.text.trim()) ?? 0;
                            // if (n > saved ||
                            //     _selectedInternalOption == null ||
                            //     _selectedOption == null) {
                            //   ScaffoldMessenger.of(context).showSnackBar(
                            //     const SnackBar(
                            //         content: Text(
                            //             'La ubicacion interna, el almacen y la cantidad son datos requeridos')),
                            //   );
                            //   return;
                            // }

                            // Bottom sheet to collect height, width, weight
                            final result = await showModalBottomSheet<
                                Map<String, dynamic>>(
                              context: context,
                              isScrollControlled: true,
                              builder: (ctx) {
                                final heightCtrl = TextEditingController();
                                final widthCtrl = TextEditingController();
                                final weightCtrl = TextEditingController();
                                final depthCtrl = TextEditingController();
                                // TextNode
                                /**
                                 * add focus to height field when modal is opened
                                 */
                                String? objectConditionSheet;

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
                                            Center(
                                              child: Text(
                                                '¿El artículo(s) es frágil o tiene superficie irregular?',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.bold),
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            Column(
                                              children: [
                                                RadioListTile<String>(
                                                  title: const Text(
                                                      'Si, es frágil o irregular'),
                                                  value: 'IRREGULAR',
                                                  groupValue:
                                                      objectConditionSheet,
                                                  onChanged: (v) {
                                                    setInnerState(() {
                                                      objectConditionSheet = v;
                                                    });
                                                  },
                                                ),
                                                RadioListTile<String>(
                                                  title: const Text(
                                                      'No, es un objeto normal'),
                                                  value: 'BOX',
                                                  groupValue:
                                                      objectConditionSheet,
                                                  onChanged: (v) {
                                                    setInnerState(() {
                                                      objectConditionSheet = v;
                                                    });
                                                  },
                                                ),
                                              ],
                                            ),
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
                                                  'saved': saved,
                                                  'depth':
                                                      depthCtrl.text.trim(),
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
                            print('result from modal: $result');
                            handleSubmit(
                              quantity: ctrl.text,
                              description: descCtrl.text,
                              warehouseId: warehouseId,
                              saved: saved,
                              receptionId: item.extraData['reception']['id'],
                              height: result['height'],
                              width: result['width'],
                              weight: result['weight'],
                              depth: result['depth'],
                              objectCondition: result['object_condition'],
                              listapioptions: listapioptions,
                              item: item,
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
          ),
          const SizedBox(height: 12),
        ],
      ],
      goBack: true,
      codeTitle: 'Ubicaciones SGA',
      listWidgetBaseAppBar: [],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
