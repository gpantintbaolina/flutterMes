import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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

class SgaPedidosList extends StatefulWidget {
  const SgaPedidosList({super.key});

  @override
  State<SgaPedidosList> createState() => _SgaPedidosListState();
}

class _SgaPedidosListState extends State<SgaPedidosList> {
  bool reloder = false;
  // Selector desde API
  bool loadingOptions = false;

  Future<void> updateArticle(id) async {
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/incidents/$id', // ajustar si aplica
        jsonData: FormData.fromMap(
            {'printed_qr': 1, '_method': 'PUT'}), // ajustar si aplica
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
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Pedidos SGA',
      urlGet: 'api/v1/sga/incidents/justPrintedQrFalse',
      reload: reloder,
      listAll: true,
      longstring: 50,
      widgetsAppbar: [
        TextButton(
            child: Icon(
              Icons.add,
              color: Theme.of(context).colorScheme.onPrimary,
            ),
            onPressed: () async {
              await RoutesV2().sgaOrderCreateLipasamSapRoute(
                context: context,
              );
              setState(() {
                reloder = !reloder;
              });
            }),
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
                            data: {'id_incident': element?['gp_id'] ?? ''}
                                .toString(),
                            size: 200,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _printQr({
                              'id_incident': element?['gp_id'] ?? ''
                            }.toString()),
                            icon: const Icon(Icons.print),
                            label: const Text('Imprimir'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => _downloadQr(
                                {'id_incident': element?['gp_id'] ?? ''}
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
          'Artículo':
              element?['article_in_warehouse']?['article']?['short_desc'] ?? '',
          'Cantidad': element?['currentTotal'] ?? '0',
          'Estado': 'Pendiente a validar guardado',
          'Fecha de reserva': element?['created_at'] ?? '',
        };
      },
    );
  }
}
