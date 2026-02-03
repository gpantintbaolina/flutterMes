import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/qr_hook.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

class SgaEtiquetList extends StatefulWidget {
  const SgaEtiquetList({super.key});

  @override
  State<SgaEtiquetList> createState() => _SgaEtiquetListState();
}

class _SgaEtiquetListState extends State<SgaEtiquetList> {
  int _currentStep = 0;
  String? _selectedOption = 'Crossdocking'; // obligatorio, por defecto
  final List<String> _options = const [
    'Crossdocking',
    'Ubicación',
  ];
  // 'Recepción'
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  List<Map<String, dynamic>> _groups = [];

  // Selectores de Ubicación (mismo comportamiento que SgaLocationForm)
  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  dynamic _selectedWarehouse;
  List<dynamic> _internalOptions = [];
  dynamic _selectedInternalOption;

  @override
  void initState() {
    super.initState();
    // Precargar almacenes para el flujo de "Ubicación"
    _fetchOptions();
  }

  Future<void> _fetchOptions() async {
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
        _apiOptions = data;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudieron cargar los almacenes')),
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

  void handleArticlesFetch(dynamic v) {
    // Placeholder para mantener la misma firma; implementar si se requiere
  }

  Future<void> _callStep1Endpoint() async {
    final opt = (_selectedOption ?? '').toLowerCase();
    if (opt == 'crossdocking') {
      await _callCrossDocking();
    } else if (opt == 'ubicacion' || opt == 'ubicación') {
      if (mounted) setState(() => _currentStep = 1);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Opción no implementada')),
      );
    }
  }

  Future<void> _callCrossDocking() async {
    try {
      final Map<String, dynamic> res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/qrJson',
        loader: true,
      );
      final data = res['data'];
      final List list = (data is List) ? data : const [];
      final List<Map<String, dynamic>> groupsMapped = [];
      for (final group in list) {
        if (group is! Map) continue;
        final groupUuid = group['group_uuid']?.toString() ?? '';
        final transfers = group['transfers'];
        final destino = transfers is List && transfers.isNotEmpty
            ? (transfers.first['warehouse_to']['name']?.toString() ?? '')
            : '';
        final List<Map<String, dynamic>> articulos = [];
        if (transfers is List) {
          for (final item in transfers) {
            if (item is! Map) continue;
            final art = item['article'];
            final shortDesc =
                (art is Map) ? (art['short_desc']?.toString() ?? '') : '';
            final quantity = item['quantity'];
            articulos.add({
              'ids_transfers': [],
              'Articulo': shortDesc,
              'cantidad': quantity,
            });
          }
        }
        groupsMapped.add({
          'qr_group': group.toString(),
          'group_uuid': groupUuid,
          'destino': destino,
          'articulos': articulos,
        });
      }
      if (!mounted) return;
      setState(() {
        _groups = groupsMapped;
        _currentStep = 1;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      snackBarFinalErrorFull(
          context: context, e: e.message ?? 'Error desconocido');
    }
  }

  Future<Uint8List> _buildQrPng(String data, {int pixels = 1181}) async {
    final painter = QrPainter(
      data: data,
      version: QrVersions.auto,
      gapless: true,
    );
    final ui.Image img = await painter.toImage(pixels.toDouble());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<void> _printQr(String data) async {
    try {
      final png = await _buildQrPng(data);
      final doc = pw.Document();
      final image = pw.MemoryImage(png);
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Center(
            child: pw.SizedBox(
              width: 10 * PdfPageFormat.cm,
              height: 10 * PdfPageFormat.cm,
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
        ),
      );
      await Printing.layoutPdf(onLayout: (format) async => doc.save());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al imprimir: $e')),
      );
    }
  }

  Future<void> _downloadQr(String data, {String? fileName}) async {
    try {
      final bytes = await _buildQrPng(data);
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/${(fileName ?? 'qr')}.png');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('QR guardado en ${file.path}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al descargar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      codeTitle: 'Generar Etiquetas SGA',
      goBack: true,
      widgetList: [
        Stepper(
          currentStep: _currentStep,
          physics: NeverScrollableScrollPhysics(),
          onStepContinue: () async {
            if (_currentStep == 0) {
              if (_selectedOption == null || _selectedOption!.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Seleccione una opción para continuar')),
                );
                return;
              }
              await _callStep1Endpoint();
            } else {
              // Pasos siguientes (si aplica)
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) setState(() => _currentStep -= 1);
          },
          controlsBuilder: (context, details) {
            if (_currentStep == 1) {
              return Row(
                children: [
                  SizedBox(width: 8),
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: Text('Cancelar'),
                  )
                ],
              );
            }
            return Row(
              children: [
                ElevatedButton(
                  onPressed: details.onStepContinue,
                  child: const Text('Continuar'),
                ),
              ],
            );
          },
          steps: [
            Step(
              title: const Text('Paso 1'),
              subtitle: const Text('Seleccione el tipo'),
              isActive: _currentStep >= 0,
              state: _currentStep > 0 ? StepState.complete : StepState.indexed,
              content: Column(
                children: _options
                    .map(
                      (opt) => RadioListTile<String>(
                        title: Text(opt),
                        value: opt,
                        groupValue: _selectedOption,
                        onChanged: (val) =>
                            setState(() => _selectedOption = val),
                      ),
                    )
                    .toList(),
              ),
            ),
            Step(
              title: const Text('Paso 2'),
              subtitle: const Text('Confirmación'),
              isActive: _currentStep >= 1,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_selectedOption == 'Ubicación') ...[
                    if (_loadingOptions)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(),
                      )
                    else ...[
                      SelectComponent(
                        label: 'Seleccionar un almacén',
                        items: _buildItems(_apiOptions),
                        value: _selectedWarehouse,
                        onChanged: (v) async {
                          setState(() {
                            _selectedWarehouse = v;
                            _selectedInternalOption = null;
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
                            _internalOptions = (sel is Map &&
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
                      SelectComponent(
                        label: 'Ubicación interna',
                        items: _buildItems(_internalOptions),
                        value: _selectedInternalOption,
                        onChanged: (v) =>
                            setState(() => _selectedInternalOption = v),
                        validator: (v) => v == null ? 'Requerido' : null,
                      ),
                    ],
                  ] else if (_selectedOption == 'Crossdocking') ...[
                    const SizedBox(height: 8),
                    if (_groups.isEmpty)
                      const Text('Sin datos')
                    else
                      Column(
                        children: _groups
                            .map(
                              (g) => Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('Grupo: ${g['group_uuid'] ?? ''}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text('Destino: ${g['destino'] ?? ''}'),
                                      const Divider(),
                                      if ((g['qr_group'] as String?)
                                              ?.isNotEmpty ==
                                          true) ...[
                                        Center(
                                          child: QrFromString(
                                            data: jsonEncode({
                                              'group_uuid': g['group_uuid']
                                            }),
                                            size: 380,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            ElevatedButton.icon(
                                              onPressed: () => _printQr(
                                                  jsonEncode({
                                                'group_uuid': g['group_uuid']
                                              })),
                                              icon: const Icon(Icons.print),
                                              label: const Text('Imprimir'),
                                            ),
                                            const SizedBox(width: 12),
                                            ElevatedButton.icon(
                                              onPressed: () => _downloadQr(
                                                jsonEncode({
                                                  'group_uuid': g['group_uuid']
                                                }),
                                                fileName:
                                                    'qr_${g['group_uuid'] ?? 'grupo'}',
                                              ),
                                              icon: const Icon(Icons.download),
                                              label: const Text('Descargar'),
                                            ),
                                          ],
                                        ),
                                        const Divider(),
                                      ] else ...[
                                        const Text('QR no disponible'),
                                        const Divider(),
                                      ],
                                      ...((g['articulos'] as List?) ?? [])
                                          .map((e) => ListTile(
                                                dense: true,
                                                contentPadding: EdgeInsets.zero,
                                                title: Text(
                                                    e['Articulo']?.toString() ??
                                                        ''),
                                                trailing:
                                                    Text('x${e['cantidad']}'),
                                              ))
                                          .toList(),
                                    ],
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                  ]
                ],
              ),
            ),
          ],
        ),
      ],
      keyForm: _formKey,
    );
  }
}
