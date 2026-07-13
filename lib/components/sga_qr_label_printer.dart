/// Componente reutilizable para imprimir la etiqueta con código QR de una
/// línea de albarán SGA (artículo + nº de pedido). Usado por
/// [SgaAlbaranReceptionDetail] y por la pantalla de distribución de
/// recepciones para que ambas impriman exactamente el mismo QR
/// (`articleId|nPedido`) con la misma etiqueta física (100×150mm).
library;

import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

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

/// Genera e imprime `copies` etiquetas (100×150mm, hasta 2 por hoja A4) con
/// un código QR de contenido `articleId|nPedido` — el mismo valor que
/// asocia un artículo físico con su línea de albarán en toda la app SGA. No
/// cambiar esta fórmula sin actualizar todos los consumidores.
Future<void> printSgaQrLabel({
  required String articleId,
  required String desc,
  required String nPedido,
  required int copies,
  String longDesc = '',
  String receptionDate = '–',
  String idAlbaran = '–',
  String slot = '–',
}) async {
  final qrData = '$articleId|$nPedido';
  final qrContent = qrData.isEmpty ? nPedido : qrData;

  final qrPainter = QrPainter(
    data: qrContent,
    version: QrVersions.auto,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
    color: const ui.Color(0xFF000000),
    emptyColor: const ui.Color(0xFFFFFFFF),
  );
  final imageData = await qrPainter.toImageData(512);
  if (imageData == null) return;
  final qrBytes = imageData.buffer.asUint8List();

  const footerText = 'Este QR únicamente puede compartirse entre artículos '
      'con el mismo código y el mismo número de albarán.';
  final footerStyle = pw.TextStyle(fontSize: 6, color: PdfColors.grey600);

  // Tamaño físico fijo de cada etiqueta: 100 × 150 mm.
  const labelW = 100 * PdfPageFormat.mm;
  const labelH = 150 * PdfPageFormat.mm;

  await Printing.layoutPdf(
    // Papel inicial sugerido en el diálogo; el usuario puede cambiarlo.
    format: PdfPageFormat.a4,
    onLayout: (format) async {
      final pdf = pw.Document();
      final img = pw.MemoryImage(qrBytes);

      // Se reparten tantas etiquetas (de tamaño fijo 100 × 150 mm) como
      // quepan en el papel elegido, centradas. En A4 (210 × 297 mm) entran 2
      // por fila; en A5 (148 × 210 mm) solo 1. Las copias van fluyendo por
      // las páginas. Sin márgenes de página, igual que la versión web.
      final colsRaw = (format.width / labelW).floor();
      final rowsRaw = (format.height / labelH).floor();
      final cols = colsRaw < 1 ? 1 : colsRaw;
      final rows = rowsRaw < 1 ? 1 : rowsRaw;
      final perPage = cols * rows;

      final labels = List.generate(
        copies,
        (_) => _buildQrLabel(
          img,
          articleId,
          desc,
          nPedido,
          qrContent,
          longDesc: longDesc,
          receptionDate: receptionDate,
          idAlbaran: idAlbaran,
          slot: slot,
          footerText: footerText,
          footerStyle: footerStyle,
        ),
      );

      for (int start = 0; start < labels.length; start += perPage) {
        final end = (start + perPage) > labels.length
            ? labels.length
            : start + perPage;
        final pageLabels = labels.sublist(start, end);
        pdf.addPage(pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.zero,
          build: (ctx) => pw.Center(
            child: pw.Wrap(
              alignment: pw.WrapAlignment.center,
              runAlignment: pw.WrapAlignment.center,
              crossAxisAlignment: pw.WrapCrossAlignment.center,
              children: pageLabels,
            ),
          ),
        ));
      }

      return pdf.save();
    },
  );
}

/// Construye una etiqueta de tamaño físico fijo 100 × 150 mm (retrato),
/// centrada y con guía de corte, para imprimirse en hoja A4 (2 por fila).
pw.Widget _buildQrLabel(
  pw.MemoryImage img,
  String articleId,
  String desc,
  String nPedido,
  String qrContent, {
  String longDesc = '',
  String receptionDate = '–',
  String idAlbaran = '–',
  String slot = '–',
  required String footerText,
  required pw.TextStyle footerStyle,
}) {
  return pw.Container(
    width: 100 * PdfPageFormat.mm,
    height: 150 * PdfPageFormat.mm,
    padding: const pw.EdgeInsets.fromLTRB(6 * PdfPageFormat.mm,
        6 * PdfPageFormat.mm, 6 * PdfPageFormat.mm, 5 * PdfPageFormat.mm),
    decoration: pw.BoxDecoration(
      // Guía de corte para hojas con varias etiquetas.
      border: pw.Border.all(color: PdfColors.grey300, width: 0.4),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Center(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(3 * PdfPageFormat.mm),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Image(img,
                width: 42 * PdfPageFormat.mm, height: 42 * PdfPageFormat.mm),
          ),
        ),
        pw.SizedBox(height: 4 * PdfPageFormat.mm),
        pw.Center(
          child: pw.Text(
            articleId.isEmpty ? '–' : articleId,
            style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold),
            textAlign: pw.TextAlign.center,
          ),
        ),
        if (desc.isNotEmpty) ...[
          pw.SizedBox(height: 1 * PdfPageFormat.mm),
          pw.Center(
            child: pw.Text(
              desc,
              style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              textAlign: pw.TextAlign.center,
              maxLines: 2,
            ),
          ),
        ],
        pw.SizedBox(height: 3.5 * PdfPageFormat.mm),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(2 * PdfPageFormat.mm),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text('Nº Pedido: ',
                  style: pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey600,
                      fontWeight: pw.FontWeight.bold)),
              pw.Text(nPedido,
                  style: pw.TextStyle(
                      fontSize: 11, fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ),
        pw.SizedBox(height: 2.5 * PdfPageFormat.mm),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(2.5 * PdfPageFormat.mm),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey50,
            borderRadius: pw.BorderRadius.circular(4),
            border: pw.Border.all(color: PdfColors.grey200, width: 0.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (longDesc.isNotEmpty) ...[
                pw.Text('Descripción larga',
                    style: pw.TextStyle(
                        fontSize: 6.5,
                        color: PdfColors.grey600,
                        fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 1),
                pw.Text(longDesc, style: pw.TextStyle(fontSize: 8), maxLines: 2),
                pw.SizedBox(height: 1.5 * PdfPageFormat.mm),
              ],
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Albarán',
                            style: pw.TextStyle(
                                fontSize: 6.5,
                                color: PdfColors.grey600,
                                fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 1),
                        pw.Text(idAlbaran,
                            style: pw.TextStyle(
                                fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 4 * PdfPageFormat.mm),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Fecha recepción',
                            style: pw.TextStyle(
                                fontSize: 6.5,
                                color: PdfColors.grey600,
                                fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 1),
                        pw.Text(receptionDate,
                            style: pw.TextStyle(
                                fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
              if (slot != '–') ...[
                pw.SizedBox(height: 1.5 * PdfPageFormat.mm),
                pw.Text('Ubicación preferente',
                    style: pw.TextStyle(
                        fontSize: 6.5,
                        color: PdfColors.grey600,
                        fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 1),
                pw.Text(slot,
                    style: pw.TextStyle(
                        fontSize: 8, fontWeight: pw.FontWeight.bold)),
              ],
            ],
          ),
        ),
        pw.SizedBox(height: 2 * PdfPageFormat.mm),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(2.5 * PdfPageFormat.mm),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey50,
            borderRadius: pw.BorderRadius.circular(3),
            border: pw.Border.all(color: PdfColors.grey200, width: 0.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Contenido del QR',
                  style: pw.TextStyle(
                      fontSize: 6.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey600)),
              pw.SizedBox(height: 1),
              pw.Text(qrContent,
                  style: pw.TextStyle(fontSize: 8, color: PdfColors.grey800)),
            ],
          ),
        ),
        pw.Spacer(),
        pw.Container(
            height: 0.5,
            color: PdfColors.grey300,
            margin: const pw.EdgeInsets.only(bottom: 2 * PdfPageFormat.mm)),
        pw.Text(footerText, style: footerStyle, textAlign: pw.TextAlign.center),
      ],
    ),
  );
}
