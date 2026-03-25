/// Constantes compartidas para tiempo de espera y mensajes de red/offline.
/// Centraliza valores para evitar números mágicos y facilitar mantenimiento.
class NetworkConstants {
  NetworkConstants._();

  /// Tiempo máximo de espera para peticiones HTTP (evitar ANR).
  static const Duration requestTimeout = Duration(seconds: 12);

  /// Mensaje lanzado al superar [requestTimeout].
  static const String timeoutMessage = 'Sin respuesta';

  /// Mensaje cuando el servidor no responde (para mostrar al usuario).
  static const String timeoutUserMessage =
      'Sin respuesta del servidor. Comprueba la conexión.';

  /// Días que se conservan ítems ya sincronizados en la cola antes de borrarlos.
  static const int syncQueueRetentionDays = 7;
}
