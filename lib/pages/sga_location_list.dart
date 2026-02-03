import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/hooks/qr_hook.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

class SgaLocationList extends StatefulWidget {
  const SgaLocationList({super.key});

  @override
  State<SgaLocationList> createState() => _SgaLocationListState();
}

class _SgaLocationListState extends State<SgaLocationList> {
  bool reloder = false;
  // Selector desde API
  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  dynamic _selectedOption;

  List<DropdownMenuItem> _buildItems(List opts) {
    return opts.map((o) {
      if (o is Map) {
        final List<dynamic> val1 =
            o['locations_into_warehouse'].map((e) => e['id']).toList();
        final val = val1.toList().join(',');
        final label =
            (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
                .toString();
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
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

  Future<void> updateArticle(id) async {
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/in/shelf/updateJustReserved', // ajustar si aplica
        jsonData: FormData.fromMap({
          'id': id,
          'reserved': 0,
        }), // ajustar si aplica
      );
      if (mounted) {
        snackBarFinalSucessFull(
            context: context, e: 'Artículo actualizado correctamente');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudo actualizar el artículo'),
        );
      }
    } finally {
      setState(() {
        reloder = !reloder; // refrescar tabla
      });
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
  void initState() {
    // TODO: implement initState
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchOptions();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Ubicaciones SGA',
      urlGet:
          'api/v1/sga/articles/in/shelf/justReserved?locations_ids=${_selectedOption ?? ''}',
      reload: reloder,
      listAll: true,
      longstring: 50,
      widgetsAppbar: [],
      listHeadersWidgets: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: SelectComponent(
                label: 'Seleccionar un almacén',
                items: _buildItems(_apiOptions),
                value: _selectedOption,
                onChanged: (v) async {
                  print(v);
                  setState(() {
                    _selectedOption = v;
                    reloder = !reloder;
                    // final sel = _apiOptions.firstWhere(
                    //   (o) {
                    //     if (o is Map) {
                    //       final val = o['id'] ?? o['value'] ?? o['code'] ?? o;
                    //       return val == v;
                    //     }
                    //     return o == v;
                    //   },
                    //   orElse: () => null,
                    // );

                    // _internalOptions = (sel is Map &&
                    //         sel['locations_into_warehouse'] is List)
                    //     ? List<dynamic>.from(
                    //         sel['locations_into_warehouse'])
                    //     : [];
                    // handleArticlesFetch(v);
                  });
                },
                validator: (v) => v == null ? 'Requerido' : null,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: SizedBox(
                    width: 200,
                    child: ButtonElevatorComponent(
                        child: 'Cross Docking',
                        colorString: Theme.of(context).colorScheme.primary,
                        colorBg: Theme.of(context).colorScheme.surface,
                        onPressed: () async {
                          await RoutesV2().sgaLocationsCrossDockingForm(
                            context: context,
                          );
                          setState(() {
                            reloder = !reloder;
                          });
                        }),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: SizedBox(
                    width: 200,
                    child: ButtonElevatorComponent(
                        child: 'Agregar Ubicación',
                        colorString: Theme.of(context).colorScheme.primary,
                        colorBg: Theme.of(context).colorScheme.surface,
                        onPressed: () async {
                          await RoutesV2().sgaLocationsForm(
                            context: context,
                          );
                          setState(() {
                            reloder = !reloder;
                          });
                        }),
                  ),
                )
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Artículos por validar que han sido ubicados',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        )
      ],
      onClick: (element) async {
        bool confirmed = false;
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) {
            return StatefulBuilder(
              builder: (ctx, setStateDialog) {
                return AlertDialog(
                  title: const Text('Confirmar guardado'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Para guardar el artículo, confirme que:'),
                      const SizedBox(height: 8),
                      Center(
                        child: SizedBox(
                          width: 200,
                          height: 200,
                          child: QrFromString(
                            data: {
                              'article_in_shelf_id': element?['gp_id'] ?? ''
                            }.toString(),
                            size: 200,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _printQr({
                              'article_in_shelf_id': element?['gp_id'] ?? ''
                            }.toString()),
                            icon: const Icon(Icons.print),
                            label: const Text('Imprimir'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => _downloadQr(
                                {'article_in_shelf_id': element?['gp_id'] ?? ''}
                                    .toString(),
                                fileName: 'qr_${element?['gp_id'] ?? ''}'),
                            icon: const Icon(Icons.download),
                            label: const Text('Descargar'),
                          ),
                        ],
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                            'Imprimió y pegó la etiqueta en el artículo'),
                        value: confirmed,
                        onChanged: (v) {
                          setStateDialog(() => confirmed = v ?? false);
                        },
                      ),
                      const SizedBox(height: 8),
                      const SizedBox(height: 8),
                      Text(
                        'Estante indicado: ${element?['Estante asígnado'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Repisa indicada: ${element?['Repisa a guardar'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () =>
                          {confirmed = false, Navigator.of(ctx).pop()},
                      child: const Text('Cancelar'),
                    ),
                    ElevatedButton(
                      onPressed: confirmed
                          ? () {
                              Navigator.of(ctx).pop(true);
                            }
                          : null,
                      child: const Text('Guardar'),
                    ),
                  ],
                );
              },
            );
          },
        );
        if (confirmed) {
          if (mounted) {
            updateArticle(element['gp_id']);
          }
        }
      },
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'Artículo': element?['article']?['short_desc'] ?? '',
          'Estante asígnado':
              element?['shelf']?['location_inner']?['name'] ?? '',
          'Repisa a guardar': element?['shelf']?['name'] ?? '',
          'Area': '${element['max_base_area']} cm²',
          'Responsable': element?['user']?['fullName'] ?? '',
          'Estado': 'Confirmar guardado',
          'Fecha de reserva': element?['created_at'] ?? '',
        };
      },
    );
  }
}
