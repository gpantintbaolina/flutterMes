/// Hoja para dibujar una firma con el dedo (mismo `finger_painter` que
/// `epis_assigment_list` y `staff_training_approvals`). Devuelve el PNG o
/// `null` si se cancela.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:finger_painter/finger_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_application_1/components/epis_ui.dart';

class EpisSignatureSheet extends StatefulWidget {
  final String title;
  final String? subtitle;

  const EpisSignatureSheet({super.key, required this.title, this.subtitle});

  static Future<Uint8List?> show(BuildContext context,
      {required String title, String? subtitle}) {
    return showModalBottomSheet<Uint8List>(
      context: context,
      isScrollControlled: true,
      enableDrag: false, // el gesto de firmar no debe cerrar la hoja
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => EpisSignatureSheet(title: title, subtitle: subtitle),
    );
  }

  @override
  State<EpisSignatureSheet> createState() => _EpisSignatureSheetState();
}

class _EpisSignatureSheetState extends State<EpisSignatureSheet> {
  final PainterController _controller = PainterController();
  final GlobalKey _boundaryKey = GlobalKey();
  bool _hasStrokes = false;
  bool _saving = false;

  void _clear() {
    _controller.clearContent();
    setState(() => _hasStrokes = false);
  }

  Future<void> _confirm() async {
    setState(() => _saving = true);
    try {
      final boundary = _boundaryKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (mounted) Navigator.of(context).pop(data!.buffer.asUint8List());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EpisSheetHeader(title: widget.title, icon: Icons.draw_outlined),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.subtitle != null) ...[
                  Text(widget.subtitle!,
                      style: TextStyle(
                          fontSize: 12.5, color: Colors.grey.shade700)),
                  const SizedBox(height: 10),
                ],
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      RepaintBoundary(
                        key: _boundaryKey,
                        child: Painter(
                          controller: _controller,
                          backgroundColor: Colors.white,
                          size: const Size(double.infinity, 220),
                          onDrawingEnded: (_) {
                            if (!_hasStrokes) {
                              setState(() => _hasStrokes = true);
                            }
                          },
                        ),
                      ),
                      if (!_hasStrokes)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Center(
                              child: Text('Firma aquí',
                                  style: TextStyle(
                                      color: Colors.grey.shade400,
                                      fontSize: 16)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _hasStrokes ? _clear : null,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Repetir'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primary,
                          minimumSize: const Size(0, 46),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: EpisPrimaryButton(
                        label: 'Confirmar firma',
                        icon: Icons.check,
                        loading: _saving,
                        onPressed: _hasStrokes ? _confirm : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
