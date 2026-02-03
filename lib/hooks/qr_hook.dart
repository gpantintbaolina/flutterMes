import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Hook/clase para generar un QR en la UI a partir de un String
class QrHook {
  /// Devuelve un widget QR listo para insertar en la UI
  static Widget build(
    String data, {
    double size = 200,
    Color backgroundColor = Colors.white,
  }) {
    return QrImageView(
      data: data,
      version: QrVersions.auto,
      size: size,
      backgroundColor: backgroundColor,
    );
  }
}

/// Widget de conveniencia para usar directamente en el árbol de widgets
class QrFromString extends StatelessWidget {
  final String data;
  final double size;
  final Color backgroundColor;

  const QrFromString({
    super.key,
    required this.data,
    this.size = 200,
    this.backgroundColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return QrHook.build(
      data,
      size: size,
      backgroundColor: backgroundColor,
    );
  }
}
