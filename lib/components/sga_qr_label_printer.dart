/// Componente reutilizable para imprimir la etiqueta con código QR de una
/// línea de albarán SGA. Desde SPEC-070 la etiqueta **la maqueta el backend**
/// (`SgaQrLabelService`): la app solo pide el HTML ya montado, lo convierte a
/// PDF con el motor de render del sistema y lo manda al diálogo de impresión.
///
/// No volver a maquetar la etiqueta aquí ni a generar el QR en local: el
/// contenido del QR (`articleId|nPedido`) y el formato 101 × 76 mm viven en
/// un único sitio para que web y app impriman exactamente lo mismo.
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Tipos de etiqueta soportados por el backend (`GET /sga/labels/qr/types`).
/// Hoy ambos resuelven la misma etiqueta; se mantienen separados para poder
/// diferenciarlos en el futuro sin tocar la app.
class SgaQrLabelType {
  /// Etiquetado de líneas de un albarán recepcionado.
  static const receptionLine = 'reception_line';

  /// Paso previo a distribuir una línea a su slot final.
  static const distributionLine = 'distribution_line';

  /// Albarán de cross docking (A5, 148 × 210 mm) de un envío a otro almacén
  /// (SPEC-078). El `id` es el `group_uuid` (string) del envío.
  static const crossdockingDocument = 'crossdocking_document';

  /// Albarán de cross docking de un envío que TODAVÍA no existe: se compone
  /// con `payload` (`POST /sga/labels/qr/render`) y el backend reserva el
  /// `group_uuid` que luego se usa al crear el envío (SPEC-078).
  static const crossdockingOrder = 'crossdocking_order';
}

/// Resultado de [printSgaQrLabelPayload].
class SgaQrRenderResult {
  /// `data` de la respuesta (`html`, `qr_content`, `copies`, `page`,
  /// `fields` y, en cross docking, `group_uuid`).
  final Map<String, dynamic> data;

  /// `false` si el usuario canceló el diálogo de impresión.
  final bool printed;

  const SgaQrRenderResult({required this.data, required this.printed});

  String get groupUuid => data['group_uuid']?.toString() ?? '';
}

/// Diálogo para elegir el número de copias antes de imprimir. Devuelve el
/// número de copias elegido, o `null` si el usuario cancela.
class SgaQrCopiesDialog extends StatefulWidget {
  final String desc;

  const SgaQrCopiesDialog({super.key, required this.desc});

  static Future<int?> show(BuildContext context, {String desc = ''}) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => SgaQrCopiesDialog(desc: desc),
    );
  }

  @override
  State<SgaQrCopiesDialog> createState() => _SgaQrCopiesDialogState();
}

class _SgaQrCopiesDialogState extends State<SgaQrCopiesDialog> {
  int _copies = 1;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setCopies(int val) {
    if (val < 1) return;
    setState(() {
      _copies = val;
      _controller.text = '$val';
      _controller.selection =
          TextSelection.collapsed(offset: _controller.text.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Imprimir etiqueta QR'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.desc.isNotEmpty)
            Text(widget.desc,
                style: const TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 16),
          const Text('Número de copias',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: _copies > 1 ? () => _setCopies(_copies - 1) : null,
              ),
              SizedBox(
                width: 64,
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    if (n != null && n >= 1) setState(() => _copies = n);
                  },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => _setCopies(_copies + 1),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.print),
          label: const Text('Imprimir'),
          onPressed: () => Navigator.of(context).pop(_copies),
        ),
      ],
    );
  }
}

/// Pide al backend el HTML de la etiqueta de la línea [id] y lo manda al
/// diálogo de impresión del sistema.
///
/// - [type] debe ser uno de [SgaQrLabelType].
/// - [copies] lo resuelve el backend: devuelve el documento ya repetido N
///   veces, así que no hay que llamar N veces ni duplicar en el cliente.
/// - `auto_print=0` evita el `<script>window.print()</script>` que necesita la
///   web: aquí el momento de imprimir lo controla la app.
///
/// Requiere red. Si falla, muestra el error en un SnackBar y no imprime.
Future<void> printSgaQrLabel({
  required BuildContext context,
  required String type,
  required dynamic id,
  required int copies,
}) async {
  try {
    final html = await GetHttpClientCustom().getHtmlDio(
      context: context,
      urlPath: 'api/v1/sga/labels/qr/print',
      queryParameters: {
        'type': type,
        'id': id,
        'copies': copies,
        'auto_print': 0,
      },
    );

    await _layoutHtml(html);
  } on DioException catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      snackBarFinalError(_qrLabelErrorMessage(e)),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      snackBarFinalError('No se pudo generar la etiqueta QR'),
    );
  }
}

/// Igual que [printSgaQrLabel] pero con varias líneas a la vez: el backend
/// devuelve UN documento con las etiquetas de todos los [ids] (cada una
/// repetida [copies] veces) y se imprime de una sola vez.
///
/// Devuelve `true` si se mandó a imprimir (el usuario no canceló).
Future<bool> printSgaQrLabels({
  required BuildContext context,
  required String type,
  required List ids,
  required int copies,
}) async {
  try {
    // `ids[0]=…&ids[1]=…`: PHP no lee `ids=1&ids=2` como array.
    final query = <String, dynamic>{
      'type': type,
      'copies': copies,
      'auto_print': 0,
    };
    for (var i = 0; i < ids.length; i++) {
      query['ids[$i]'] = ids[i];
    }
    final html = await GetHttpClientCustom().getHtmlDio(
      context: context,
      urlPath: 'api/v1/sga/labels/qr/print',
      queryParameters: query,
    );
    return await _layoutHtml(html);
  } on DioException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        snackBarFinalError(_qrLabelErrorMessage(e)),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        snackBarFinalError('No se pudieron generar las etiquetas QR'),
      );
    }
  }
  return false;
}

/// Igual que [printSgaQrLabel] pero para los tipos que se componen con datos
/// (`payload`) porque el registro todavía no existe, p.ej.
/// [SgaQrLabelType.crossdockingOrder]: `POST /sga/labels/qr/render` y se
/// imprime el `html` devuelto.
///
/// Devuelve el resultado (con el `group_uuid` reservado, aunque el usuario
/// cancele la impresión) o `null` si la petición falla; en ese caso muestra
/// el error en un SnackBar.
Future<SgaQrRenderResult?> printSgaQrLabelPayload({
  required BuildContext context,
  required String type,
  required Map<String, dynamic> payload,
  required int copies,
}) async {
  try {
    final response = await GetHttpClientCustom().postDio(
      context: context,
      urlPath: 'api/v1/sga/labels/qr/render',
      jsonData: FormData.fromMap({
        'type': type,
        'payload': payload,
        'copies': copies,
        'auto_print': 0,
      }),
    );
    if (response == null) return null;
    final raw = response.data;
    final body = raw is String ? jsonDecode(raw) : raw;
    final data = body is Map ? body['data'] : null;
    if (data is! Map || data['html'] is! String) {
      throw const FormatException('Respuesta sin html');
    }
    final result = Map<String, dynamic>.from(data);
    final printed = await _layoutHtml(result['html'] as String);
    return SgaQrRenderResult(data: result, printed: printed);
  } on DioException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        snackBarFinalError(_qrLabelErrorMessage(e)),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        snackBarFinalError('No se pudo generar la etiqueta QR'),
      );
    }
  }
  return null;
}

/// Convierte el HTML de la etiqueta a PDF y abre el diálogo de impresión.
/// Devuelve `false` si el usuario lo cancela.
Future<bool> _layoutHtml(String html) {
  return Printing.layoutPdf(
    // Papel sugerido en el diálogo: A4, que es el que tiene cargado la
    // mayoría de impresoras. El usuario puede cambiarlo ahí mismo (p.ej. a
    // la etiqueta de 101 × 76 mm de la impresora térmica) y el documento se
    // vuelve a renderizar con [onLayout].
    format: PdfPageFormat.a4,
    // Se renderiza con el formato que el usuario elige en el diálogo, no con
    // uno fijo: así no hay reescalado. El CSS de la plantilla fija la
    // etiqueta en mm, así que sale al tamaño físico correcto en cualquier
    // papel; en A4 sobra margen alrededor.
    onLayout: (format) => Printing.convertHtml(
      format: format,
      html: html,
    ),
  );
}

/// El endpoint devuelve **JSON** también en los errores (nunca HTML), con dos
/// formas: `{"message": "..."}` o `{"errors": {"campo": ["..."]}}`. Se cubren
/// las dos antes de caer al [errorMessage] genérico de la plataforma.
String _qrLabelErrorMessage(DioException e) {
  try {
    final body = jsonDecode(e.message ?? '');
    if (body is Map) {
      final message = body['message'];
      if (message is String && message.isNotEmpty) return message;
      final errors = body['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return first.first.toString();
        if (first is String) return first;
      }
    }
  } catch (_) {
    // Cuerpo no parseable: se usa el mensaje genérico de abajo.
  }
  return errorMessage(e)?.toString() ?? 'No se pudo generar la etiqueta QR';
}
