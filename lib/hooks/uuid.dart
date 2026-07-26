import 'dart:math';

/// Genera un UUID v4 (RFC 4122) sin dependencias externas.
///
/// Se usa como `idempotency_key` para la generación de albaranes SAP: el móvil
/// genera la clave una sola vez por intento de recepción y la reutiliza en los
/// reintentos, de forma que el backend no cree un segundo albarán en SAP tras
/// un corte de red.
String uuidV4() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
  // Versión (4) y variante (RFC 4122) según spec.
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
