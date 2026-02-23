import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/network_constants.dart';
import 'package:flutter_application_1/database/app_database.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Abstrae obtención y guardado de datos de órdenes GMAO: API si hay conexión, BD local si no.
class GmaoOfflineRepository {
  GmaoOfflineRepository({
    required AppDatabase db,
    required ConnectivityProvider connectivity,
  })  : _db = db,
        _connectivity = connectivity;

  final AppDatabase _db;
  final ConnectivityProvider _connectivity;

  bool get isOnline => _connectivity.isOnline;

  /// Listado de órdenes: desde API (y guarda en caché) o desde BD local.
  Future<List<Map<String, dynamic>>> getOrdersList(
    BuildContext context, {
    String filterMode = 'app/list',
    String urlPath = 'api/v1/gmao/order2/app/list',
    bool forceFromApi = false,
  }) async {
    if (_connectivity.isOnline && !forceFromApi) {
      try {
        final response = await GetHttpClientCustom()
            .getDio(
              context: context,
              loader: false,
              urlPath: '$urlPath?isList=true&paginate=1000&page=1',
            )
            .timeout(
              NetworkConstants.requestTimeout,
              onTimeout: () => throw TimeoutException(NetworkConstants.timeoutMessage),
            );
        final List listRaw = response['data'] is Map
            ? (response['data']['data'] ?? response['data'])
            : response['data'] is List
                ? response['data']
                : [];
        final List<Map<String, dynamic>> list =
            listRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        await saveOrdersListToCache(list, filterMode: filterMode);
        return list;
      } catch (_) {
        // Si falla la red, intentar desde caché
        return getOrdersListFromCache(filterMode: filterMode);
      }
    }
    return getOrdersListFromCache(filterMode: filterMode);
  }

  /// Lee el listado desde la BD local.
  Future<List<Map<String, dynamic>>> getOrdersListFromCache({
    String filterMode = 'app/list',
  }) async {
    final rows = await (_db.select(_db.gmaoOrdersList)
          ..where((t) => t.filterMode.equals(filterMode)))
        .get();
    return rows
        .map((r) => Map<String, dynamic>.from(jsonDecode(r.payloadJson)))
        .toList();
  }

  /// Guarda en caché el listado devuelto por el API (reemplaza entradas con mismo filterMode).
  Future<void> saveOrdersListToCache(
    List<Map<String, dynamic>> list, {
    String filterMode = 'app/list',
  }) async {
    final now = DateTime.now();
    final companions = <GmaoOrdersListCompanion>[];
    for (final item in list) {
      final id = item['id'];
      if (id == null) continue;
      final orderId = id is int ? id : int.tryParse(id.toString());
      if (orderId == null) continue;
      companions.add(GmaoOrdersListCompanion.insert(
        orderId: Value(orderId),
        payloadJson: jsonEncode(item),
        filterMode: Value(filterMode),
        syncedAt: now,
      ));
    }
    await _db.transaction(() async {
      await (_db.delete(_db.gmaoOrdersList)
            ..where((t) => t.filterMode.equals(filterMode)))
          .go();
      if (companions.isEmpty) return;
      await _db.batch((batch) {
        batch.insertAll(
          _db.gmaoOrdersList,
          companions,
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }

  /// Detalle de una orden: desde API (y guarda en caché) o desde BD local.
  Future<Map<String, dynamic>?> getOrderDetail(
    BuildContext context,
    int orderId, {
    bool forceFromApi = false,
  }) async {
    if (_connectivity.isOnline && !forceFromApi) {
      try {
        final response = await GetHttpClientCustom()
            .getDio(
              context: context,
              loader: false,
              urlPath: 'api/v1/gmao/order2/$orderId',
            )
            .timeout(
              NetworkConstants.requestTimeout,
              onTimeout: () => throw TimeoutException(NetworkConstants.timeoutMessage),
            );
        final register = response['data'];
        if (register is Map) {
          final data = Map<String, dynamic>.from(register);
          await saveOrderDetailToCache(orderId, data);
          return data;
        }
        return null;
      } catch (_) {
        return getOrderDetailFromCache(orderId);
      }
    }
    return getOrderDetailFromCache(orderId);
  }

  /// Lee el detalle de una orden desde la BD local.
  Future<Map<String, dynamic>?> getOrderDetailFromCache(int orderId) async {
    final row = await (_db.select(_db.gmaoOrderDetail)
          ..where((t) => t.orderId.equals(orderId)))
        .getSingleOrNull();
    if (row == null) return null;
    return Map<String, dynamic>.from(jsonDecode(row.payloadJson));
  }

  /// Guarda en caché el detalle de una orden.
  Future<void> saveOrderDetailToCache(int orderId, Map<String, dynamic> data) async {
    await _db.into(_db.gmaoOrderDetail).insert(
          GmaoOrderDetailCompanion.insert(
            orderId: Value(orderId),
            payloadJson: jsonEncode(data),
            downloadedAt: DateTime.now(),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  /// Maestros: estados. Desde API (y guarda en caché) o desde BD local.
  Future<List<Map<String, dynamic>>> getStatusList(
    BuildContext context, {
    bool forceFromApi = false,
  }) async {
    if (_connectivity.isOnline && !forceFromApi) {
      try {
        final response = await GetHttpClientCustom()
            .getDio(
              context: context,
              loader: false,
              urlPath: 'api/v1/gmao/status/list',
            )
            .timeout(
              NetworkConstants.requestTimeout,
              onTimeout: () => throw TimeoutException(NetworkConstants.timeoutMessage),
            );
        final register = response['data'];
        if (register is List) {
          final list =
              register.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          await _saveStatusListToCache(list);
          return list;
        }
      } catch (_) {}
    }
    return _getStatusListFromCache();
  }

  Future<List<Map<String, dynamic>>> _getStatusListFromCache() async {
    final rows = await _db.select(_db.gmaoStatus).get();
    return rows
        .map((r) => {'id': r.id, 'name_status': r.nameStatus})
        .toList();
  }

  Future<void> _saveStatusListToCache(List<Map<String, dynamic>> list) async {
    final now = DateTime.now();
    final companions = <GmaoStatusCompanion>[];
    for (final item in list) {
      final id = item['id'];
      if (id == null) continue;
      final idInt = id is int ? id : int.tryParse(id.toString()) ?? 0;
      final name = item['name_status']?.toString() ?? '';
      companions.add(GmaoStatusCompanion.insert(
        id: Value(idInt),
        nameStatus: name,
        cachedAt: now,
      ));
    }
    await _db.transaction(() async {
      await _db.delete(_db.gmaoStatus).go();
      if (companions.isEmpty) return;
      await _db.batch((batch) {
        batch.insertAll(
          _db.gmaoStatus,
          companions,
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }

  /// Maestros: prioridades.
  Future<List<Map<String, dynamic>>> getPriorityList(
    BuildContext context, {
    bool forceFromApi = false,
  }) async {
    if (_connectivity.isOnline && !forceFromApi) {
      try {
        final response = await GetHttpClientCustom()
            .getDio(
              context: context,
              loader: false,
              urlPath: 'api/v1/gmao/priority/list',
            )
            .timeout(
              NetworkConstants.requestTimeout,
              onTimeout: () => throw TimeoutException(NetworkConstants.timeoutMessage),
            );
        final register = response['data'];
        if (register is List) {
          final list =
              register.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          await _savePriorityListToCache(list);
          return list;
        }
      } catch (_) {}
    }
    return _getPriorityListFromCache();
  }

  Future<List<Map<String, dynamic>>> _getPriorityListFromCache() async {
    final rows = await _db.select(_db.gmaoPriority).get();
    return rows
        .map((r) => {'id': r.id, 'name_priority': r.namePriority})
        .toList();
  }

  Future<void> _savePriorityListToCache(List<Map<String, dynamic>> list) async {
    final now = DateTime.now();
    final companions = <GmaoPriorityCompanion>[];
    for (final item in list) {
      final id = item['id'];
      if (id == null) continue;
      final idInt = id is int ? id : int.tryParse(id.toString()) ?? 0;
      final name = item['name_priority']?.toString() ?? '';
      companions.add(GmaoPriorityCompanion.insert(
        id: Value(idInt),
        namePriority: name,
        cachedAt: now,
      ));
    }
    await _db.transaction(() async {
      await _db.delete(_db.gmaoPriority).go();
      if (companions.isEmpty) return;
      await _db.batch((batch) {
        batch.insertAll(
          _db.gmaoPriority,
          companions,
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }

  /// Añade una operación a la cola de sincronización (offline).
  Future<void> enqueueSync({
    required int orderId,
    required String action,
    required String method,
    required String urlPath,
    required Map<String, dynamic> body,
  }) async {
    await _db.into(_db.syncQueue).insert(
          SyncQueueCompanion.insert(
            orderId: orderId,
            action: action,
            method: method,
            urlPath: urlPath,
            bodyJson: jsonEncode(body),
            createdAt: DateTime.now(),
          ),
        );
  }

  /// Cuenta de ítems pendientes en la cola.
  Future<int> pendingSyncCount() async {
    final rows = await (_db.select(_db.syncQueue)
          ..where((t) => t.syncedAt.isNull()))
        .get();
    return rows.length;
  }

  /// Obtiene los ítems pendientes de la cola (para sincronizar).
  Future<List<SyncQueueData>> getPendingSyncItems() async {
    return await (_db.select(_db.syncQueue)
          ..where((t) => t.syncedAt.isNull()))
        .get();
  }

  /// Marca un ítem de la cola como sincronizado.
  Future<void> markSyncItemSynced(int id) async {
    await (_db.update(_db.syncQueue)..where((t) => t.id.equals(id)))
        .write(SyncQueueCompanion(syncedAt: Value(DateTime.now())));
  }

  /// Marca un ítem de la cola con error.
  Future<void> markSyncItemError(int id, String message) async {
    await (_db.update(_db.syncQueue)..where((t) => t.id.equals(id)))
        .write(SyncQueueCompanion(errorMessage: Value(message)));
  }

  /// Procesa la cola: envía cada ítem pendiente al API. Requiere contexto (para Dio).
  /// Retorna mapa con 'synced' y 'failed' (cantidades).
  Future<Map<String, int>> processSyncQueue(BuildContext context) async {
    final items = await getPendingSyncItems();
    int synced = 0;
    int failed = 0;
    for (final item in items) {
      try {
        final body = Map<String, dynamic>.from(
            jsonDecode(item.bodyJson) as Map);
        await GetHttpClientCustom()
            .postDio(
              context: context,
              loader: false,
              urlPath: item.urlPath,
              jsonData: FormData.fromMap(body),
            )
            .timeout(
              NetworkConstants.requestTimeout,
              onTimeout: () => throw TimeoutException(NetworkConstants.timeoutMessage),
            );
        await markSyncItemSynced(item.id);
        synced++;
      } catch (e) {
        await markSyncItemError(item.id, e.toString());
        failed++;
      }
    }
    if (synced > 0) {
      await deleteOldSyncedQueueItems();
    }
    return {'synced': synced, 'failed': failed};
  }

  /// Borra ítems ya sincronizados con más de [daysOld] días.
  Future<void> deleteOldSyncedQueueItems({
    int daysOld = NetworkConstants.syncQueueRetentionDays,
  }) async {
    final limit = DateTime.now().subtract(Duration(days: daysOld));
    await (_db.delete(_db.syncQueue)
          ..where((t) => t.syncedAt.isNotNull() &
              t.syncedAt.isSmallerThan(Variable<DateTime>(limit))))
        .go();
  }
}
