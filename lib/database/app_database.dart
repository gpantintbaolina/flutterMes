import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';

part 'app_database.g.dart';

/// Caché del listado de órdenes (api/v1/gmao/order2/app/list o /list).
class GmaoOrdersList extends Table {
  IntColumn get orderId => integer()();
  TextColumn get payloadJson => text()();
  TextColumn get filterMode => text().withDefault(const Constant('app/list'))();
  DateTimeColumn get syncedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {orderId};
}

/// Caché del detalle de una orden (api/v1/gmao/order2/{id}).
class GmaoOrderDetail extends Table {
  IntColumn get orderId => integer()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get downloadedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {orderId};
}

/// Maestro: estados (api/v1/gmao/status/list).
class GmaoStatus extends Table {
  IntColumn get id => integer()();
  TextColumn get nameStatus => text()();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Maestro: prioridades (api/v1/gmao/priority/list).
class GmaoPriority extends Table {
  IntColumn get id => integer()();
  TextColumn get namePriority => text()();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Cola de operaciones pendientes de enviar al API.
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get orderId => integer()();
  TextColumn get action => text()();
  TextColumn get method => text()();
  TextColumn get urlPath => text()();
  TextColumn get bodyJson => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get syncedAt => dateTime().nullable()();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
}

/// Eventos de trazabilidad (sesiones, pantallas, foreground/background)
/// pendientes de enviar a api/v1/telemetry/events. Se borran al enviarse.
class TelemetryEvents extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// UUID del evento: el backend deduplica por él cuando un lote se reenvía
  /// (p. ej. se guardó pero la respuesta no llegó). Nullable solo por las
  /// filas creadas antes de la versión 3; `flush` les asigna uno al enviar.
  TextColumn get eventId => text().nullable()();
  TextColumn get eventType => text()();
  TextColumn get sessionId => text().nullable()();
  IntColumn get userId => integer().nullable()();

  /// Tenant (URL base) al que pertenece el evento: solo se envía con un
  /// token de ese mismo tenant.
  TextColumn get tenant => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get occurredAt => dateTime()();
}

@DriftDatabase(tables: [
  GmaoOrdersList,
  GmaoOrderDetail,
  GmaoStatus,
  GmaoPriority,
  SyncQueue,
  TelemetryEvents,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Para tests: p. ej. `AppDatabase.forTesting(NativeDatabase.memory())`.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // Se crea ya con todas las columnas actuales (incluida eventId).
            await m.createTable(telemetryEvents);
          } else if (from < 3) {
            await m.addColumn(telemetryEvents, telemetryEvents.eventId);
          }
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'gmao_offline.db'));
    if (Platform.isAndroid) {
      await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    }
    return NativeDatabase.createInBackground(file);
  });
}
