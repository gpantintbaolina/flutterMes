import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/database/app_database.dart';
import 'package:flutter_application_1/services/telemetry/device_identity.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Trazabilidad teléfono + usuario.
///
/// Un teléfono ([DeviceIdentity]) puede ser usado por varios operarios; cada
/// login abre una sesión (`session_id`) que une teléfono y usuario hasta el
/// logout o la expiración del token.
///
/// - Todas las peticiones HTTP llevan [requestHeaders] (X-Device-Id,
///   X-Session-Id...), así el backend puede auditar cada endpoint llamado.
/// - Los eventos de uso (sesión, pantallas, foreground/background) se guardan
///   en Drift y se envían en lote a `api/v1/telemetry/events` cuando hay red.
class TelemetryService {
  TelemetryService._();
  static final TelemetryService instance = TelemetryService._();

  static const eventsPath = 'api/v1/telemetry/events';
  static const _sessionKey = 'telemetrySessionId';
  static const _sessionUserKey = 'telemetrySessionUserId';
  static const _batchSize = 200;
  static const _flushThreshold = 20;
  static const _maxStoredEvents = 5000;
  static const _maxEventAge = Duration(days: 30);

  AppDatabase? _db;
  DeviceIdentity? _device;
  String? _sessionId;
  int? _sessionUserId;
  bool _flushing = false;
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  StreamSubscription<List<ConnectivityResult>>? _connectivity;

  // Pantalla visible actualmente (para calcular el tiempo en cada una).
  String? _currentScreen;
  DateTime? _screenSince;
  bool _inForeground = true;

  DeviceIdentity? get device => _device;
  String? get sessionId => _sessionId;

  /// Cabeceras que se añaden a todas las peticiones al API.
  Map<String, String> get requestHeaders {
    final d = _device;
    if (d == null) return const {};
    return {
      'X-Device-Id': d.deviceId,
      'X-Installation-Id': d.installationId,
      'X-App-Version': d.appVersion,
      'X-Platform': d.platform,
      if (_sessionId != null) 'X-Session-Id': _sessionId!,
    };
  }

  /// Llamar una vez en `main()` antes de `runApp`.
  Future<void> init(AppDatabase db) async {
    _db = db;
    try {
      _device = await DeviceIdentity.load();
    } catch (_) {}

    final pref = await SharedPreferences.getInstance();
    _sessionId = pref.getString(_sessionKey);
    _sessionUserId = pref.getInt(_sessionUserKey);
    final token = pref.getString('tokenUser') ?? '';
    if (token.isEmpty) {
      // Sesión huérfana (p. ej. se borraron datos del token): cerrarla.
      if (_sessionId != null) await endSession(reason: 'orphan');
    } else if (_sessionId == null) {
      // Usuario ya logueado antes de existir la trazabilidad (actualización
      // de la app): abrir sesión con el usuario guardado.
      final user = jsonDecode(pref.getString('user') ?? '{}');
      final userId = user is Map ? user['id'] : null;
      if (userId is int) await startSession(userId: userId, reason: 'resume');
    } else {
      await _enqueue('app_start', {});
    }

    _lifecycle = AppLifecycleListener(
      onResume: _onForeground,
      onPause: _onBackground,
    );
    _connectivity = Connectivity().onConnectivityChanged.listen((result) {
      if (result.any((r) => r != ConnectivityResult.none)) flush();
    }, onError: (_) {});
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => flush());
    unawaited(flush());
  }

  /// Abre una sesión nueva para [userId] en este teléfono (tras el login).
  Future<void> startSession({required int userId, String reason = 'login'}) async {
    if (_sessionId != null) await endSession(reason: 'replaced');
    _sessionId = const Uuid().v4();
    _sessionUserId = userId;
    final pref = await SharedPreferences.getInstance();
    await pref.setString(_sessionKey, _sessionId!);
    await pref.setInt(_sessionUserKey, userId);
    await _enqueue('session_start', {
      'reason': reason,
      'device': _device?.toJson() ?? {},
    });
    unawaited(flush());
  }

  /// Cierra la sesión actual (logout, token expirado...). No hace nada si no
  /// hay sesión abierta, así que es seguro llamarlo varias veces.
  Future<void> endSession({String reason = 'logout'}) async {
    if (_sessionId == null) return;
    _closeScreen();
    await _enqueue('session_end', {'reason': reason});
    // Se captura el token ahora porque el logout lo borra justo después.
    final pref = await SharedPreferences.getInstance();
    unawaited(flush(
      token: pref.getString('tokenUser'),
      tenant: pref.getString('tenancy'),
    ));
    _sessionId = null;
    _sessionUserId = null;
    _currentScreen = null;
    await pref.remove(_sessionKey);
    await pref.remove(_sessionUserKey);
  }

  /// Llamado por [TelemetryNavigatorObserver] al cambiar la pantalla visible.
  void onScreenChanged(String screen) {
    if (screen == _currentScreen) return;
    _closeScreen();
    _currentScreen = screen;
    _screenSince = DateTime.now();
  }

  /// Registra el tiempo pasado en la pantalla actual.
  void _closeScreen() {
    final screen = _currentScreen;
    final since = _screenSince;
    if (screen == null || since == null || !_inForeground) return;
    final now = DateTime.now();
    _screenSince = now;
    unawaited(_enqueue('screen_view', {
      'screen': screen,
      'started_at': since.toUtc().toIso8601String(),
      'ended_at': now.toUtc().toIso8601String(),
      'duration_ms': now.difference(since).inMilliseconds,
    }));
  }

  void _onForeground() {
    if (_inForeground) return;
    _inForeground = true;
    _screenSince = DateTime.now();
    unawaited(_enqueue('app_foreground', {'screen': _currentScreen}));
    unawaited(flush());
  }

  void _onBackground() {
    if (!_inForeground) return;
    _closeScreen();
    _inForeground = false;
    unawaited(_enqueue('app_background', {'screen': _currentScreen}));
    unawaited(flush());
  }

  Future<void> _enqueue(String type, Map<String, dynamic> data) async {
    final db = _db;
    if (db == null) return;
    // Capturar antes de cualquier await: endSession los pone a null.
    final sessionId = _sessionId;
    final userId = _sessionUserId;
    try {
      final pref = await SharedPreferences.getInstance();
      await db.into(db.telemetryEvents).insert(TelemetryEventsCompanion.insert(
            eventId: Value(const Uuid().v4()),
            eventType: type,
            sessionId: Value(sessionId),
            userId: Value(userId),
            tenant: pref.getString('tenancy') ?? '',
            payloadJson: jsonEncode(data),
            occurredAt: DateTime.now(),
          ));
      final pending = await _pendingCount(db);
      if (pending >= _flushThreshold) unawaited(flush());
    } catch (_) {
      // La trazabilidad nunca debe romper la app.
    }
  }

  Future<int> _pendingCount(AppDatabase db) async {
    final count = db.telemetryEvents.id.count();
    final row = await (db.selectOnly(db.telemetryEvents)..addColumns([count]))
        .getSingle();
    return row.read(count) ?? 0;
  }

  /// Envía los eventos pendientes del tenant actual. Si falla (sin red,
  /// endpoint no disponible...) se quedan en la cola para el siguiente intento.
  Future<void> flush({String? token, String? tenant}) async {
    final db = _db;
    if (db == null || _flushing) return;
    _flushing = true;
    try {
      final pref = await SharedPreferences.getInstance();
      token ??= pref.getString('tokenUser') ?? '';
      tenant ??= pref.getString('tenancy') ?? '';
      await _prune(db);
      if (token.isEmpty || tenant.isEmpty) return;

      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        contentType: 'application/json',
        // No se lee el cuerpo de la respuesta. Con bytes Dio no intenta
        // interpretar el Content-Type (el backend devuelve `*`, que Dio no
        // sabe parsear y deja un warning con stacktrace en cada flush).
        responseType: ResponseType.bytes,
        headers: {'authorization': 'Bearer $token', ...requestHeaders},
      ));
      while (true) {
        final rows = await (db.select(db.telemetryEvents)
              ..where((t) => t.tenant.equals(tenant!))
              ..orderBy([(t) => OrderingTerm.asc(t.id)])
              ..limit(_batchSize))
            .get();
        if (rows.isEmpty) break;
        final eventIds = await _ensureEventIds(db, rows);
        await dio.post(tenant + eventsPath, data: {
          'device': _device?.toJson() ?? {},
          'events': rows
              .map((e) => {
                    'event_id': eventIds[e.id],
                    'type': e.eventType,
                    'session_id': e.sessionId,
                    'user_id': e.userId,
                    'occurred_at': e.occurredAt.toUtc().toIso8601String(),
                    'data': jsonDecode(e.payloadJson),
                  })
              .toList(),
        });
        await (db.delete(db.telemetryEvents)
              ..where((t) => t.id.isIn(rows.map((e) => e.id))))
            .go();
        if (rows.length < _batchSize) break;
      }
    } catch (_) {
      // Se reintenta en el siguiente flush.
    } finally {
      _flushing = false;
    }
  }

  /// Devuelve el `event_id` de cada fila (por `id`). A las filas encoladas
  /// antes de existir la columna (versión 3) se les asigna uno y se guarda
  /// antes de enviar, para que un reenvío del mismo lote lleve el mismo id.
  Future<Map<int, String>> _ensureEventIds(
      AppDatabase db, List<TelemetryEvent> rows) async {
    final ids = <int, String>{};
    for (final row in rows) {
      var eventId = row.eventId;
      if (eventId == null || eventId.isEmpty) {
        eventId = const Uuid().v4();
        await (db.update(db.telemetryEvents)..where((t) => t.id.equals(row.id)))
            .write(TelemetryEventsCompanion(eventId: Value(eventId)));
      }
      ids[row.id] = eventId;
    }
    return ids;
  }

  /// Evita que la cola crezca sin límite si el backend no está disponible.
  Future<void> _prune(AppDatabase db) async {
    final cutoff = DateTime.now().subtract(_maxEventAge);
    await (db.delete(db.telemetryEvents)
          ..where((t) => t.occurredAt.isSmallerThanValue(cutoff)))
        .go();
    final pending = await _pendingCount(db);
    if (pending > _maxStoredEvents) {
      final oldest = await (db.selectOnly(db.telemetryEvents)
            ..addColumns([db.telemetryEvents.id])
            ..orderBy([OrderingTerm.asc(db.telemetryEvents.id)])
            ..limit(pending - _maxStoredEvents))
          .map((r) => r.read(db.telemetryEvents.id)!)
          .get();
      await (db.delete(db.telemetryEvents)..where((t) => t.id.isIn(oldest)))
          .go();
    }
  }

  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    _connectivity?.cancel();
  }
}
