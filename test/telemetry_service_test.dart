import 'package:drift/native.dart';
import 'package:flutter_application_1/database/app_database.dart';
import 'package:flutter_application_1/services/telemetry/telemetry_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  final telemetry = TelemetryService.instance;

  Future<List<TelemetryEvent>> events() =>
      db.select(db.telemetryEvents).get();

  setUpAll(() async {
    // Sin token: flush no intenta enviar nada y los eventos quedan en cola.
    SharedPreferences.setMockInitialValues({'tenancy': 'https://demo.tenant.x/'});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await telemetry.init(db);
  });

  tearDownAll(() async {
    telemetry.dispose();
    await db.close();
  });

  test('sin usuario logueado no hay sesión ni X-Session-Id', () async {
    expect(telemetry.sessionId, isNull);
    expect(telemetry.requestHeaders['X-Device-Id'], isNotEmpty);
    expect(telemetry.requestHeaders.containsKey('X-Session-Id'), isFalse);
    expect(await events(), isEmpty);
  });

  test('un teléfono con dos usuarios: mismo dispositivo, sesiones distintas',
      () async {
    final deviceId = telemetry.requestHeaders['X-Device-Id'];

    await telemetry.startSession(userId: 1);
    final sessionA = telemetry.sessionId;
    expect(telemetry.requestHeaders['X-Session-Id'], sessionA);

    telemetry.onScreenChanged('/dashboardPage');
    telemetry.onScreenChanged('/gmaoList');
    await telemetry.endSession();
    expect(telemetry.sessionId, isNull);
    expect(telemetry.requestHeaders.containsKey('X-Session-Id'), isFalse);

    // Segundo logout: no-op.
    await telemetry.endSession();

    await telemetry.startSession(userId: 2);
    final sessionB = telemetry.sessionId;
    expect(sessionB, isNot(sessionA));
    expect(telemetry.requestHeaders['X-Device-Id'], deviceId);

    // Dejar que terminen los inserts lanzados sin await.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final rows = await events();
    final a = rows.where((e) => e.sessionId == sessionA).toList();
    expect(a.map((e) => e.eventType),
        ['session_start', 'screen_view', 'screen_view', 'session_end']);
    expect(a.every((e) => e.userId == 1), isTrue);
    expect(a[1].payloadJson, contains('/dashboardPage'));
    expect(a[2].payloadJson, contains('/gmaoList'));

    final b = rows.where((e) => e.sessionId == sessionB).toList();
    expect(b.single.eventType, 'session_start');
    expect(b.single.userId, 2);
    expect(rows.every((e) => e.tenant == 'https://demo.tenant.x/'), isTrue);
  });

  test('cada evento encolado lleva un event_id uuid distinto', () async {
    final rows = await events();
    expect(rows, isNotEmpty);
    final uuid = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    expect(rows.every((e) => uuid.hasMatch(e.eventId ?? '')), isTrue);
    expect(rows.map((e) => e.eventId).toSet().length, rows.length);
  });

  test('migración v2 → v3 añade event_id sin perder la cola', () async {
    // Base de datos tal como la dejaba la versión 2 (sin event_id).
    final executor = NativeDatabase.memory(setup: (raw) {
      raw.execute('CREATE TABLE telemetry_events ('
          'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
          'event_type TEXT NOT NULL, session_id TEXT NULL, '
          'user_id INTEGER NULL, tenant TEXT NOT NULL, '
          'payload_json TEXT NOT NULL, occurred_at INTEGER NOT NULL)');
      raw.execute("INSERT INTO telemetry_events "
          "(event_type, tenant, payload_json, occurred_at) "
          "VALUES ('app_start', 't', '{}', 0)");
      raw.execute('PRAGMA user_version = 2');
    });
    final old = AppDatabase.forTesting(executor);
    final rows = await old.select(old.telemetryEvents).get();
    expect(rows.single.eventType, 'app_start');
    expect(rows.single.eventId, isNull);
    await old.close();
  });
}
