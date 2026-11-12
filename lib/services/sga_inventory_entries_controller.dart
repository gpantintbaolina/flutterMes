import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Debounce window for quantity/notes edits before firing POST /results.
const int kInventoryDebounceMs = 400;

/// Orchestrates the per-entry state of the inventory work order screen.
///
/// - Holds [CountEntry] instances keyed by `(slotId, articleId)`.
/// - Debounces quantity/notes changes and fires `POST /v1/sga/inventory-tasks/
///   {id}/results` once the user stops typing.
/// - Issues `DELETE /v1/sga/inventory-tasks/{id}/results/{remoteId}` when the
///   operator marks an already-persisted entry as "no cuento este ítem".
/// - Hydrates state from `my_results[]` returned by `GET /work-order` so the
///   operator picks up where they left off.
/// - Exposes [registerUnexpected] for the "found item" modal: persists
///   immediately and adds the new entry to the in-memory map.
class InventoryEntriesController extends ChangeNotifier {
  InventoryEntriesController({
    required this.taskId,
    required BuildContext context,
  }) : _context = context;

  final int taskId;
  BuildContext _context;

  final Map<String, CountEntry> _entries = {};
  final Map<String, Timer> _debounceTimers = {};
  // Per-entry serialized request chain: ensures POST→DELETE order when the
  // user toggles "no cuento" before the first POST has returned.
  final Map<String, Future<void>> _pendingChains = {};

  bool _disposed = false;

  /// TOBALINA-1037: conteos de kit guardados, clave `slotId:kitId` (uno por
  /// operario, hueco y kit; reenviar actualiza).
  final Map<String, MyKitResult> _kitResults = {};

  static String kitKey(int slotId, int kitId) => '$slotId:$kitId';

  MyKitResult? kitResultFor(int slotId, int kitId) =>
      _kitResults[kitKey(slotId, kitId)];

  List<MyKitResult> get kitResultsList =>
      _kitResults.values.toList(growable: false);

  Map<String, CountEntry> get entries => _entries;

  List<CountEntry> get entriesList => _entries.values.toList(growable: false);

  CountEntry? entryFor(int slotId, int articleId) =>
      _entries[CountEntry.pairKeyFor(slotId, articleId)];

  /// Returns the article-level "not found" entry if the operator has marked
  /// this article as not present in the warehouse.
  CountEntry? entryForNotFound(int articleId) =>
      _entries[CountEntry.notFoundKey(articleId)];

  /// Allows replacing the captured context when the parent widget rebuilds.
  void updateContext(BuildContext context) {
    if (_disposed) return;
    _context = context;
  }

  // ---------------------------------------------------------------------------
  // Hydration
  // ---------------------------------------------------------------------------

  /// Builds [CountEntry] instances from the planned slots/articles + any
  /// previous `my_results[]` already saved by the operator.
  void hydrateFromResponse(WorkOrderResponse response) {
    // Reset existing entries (safe to call multiple times — disposes the old
    // text controllers).
    for (final e in _entries.values) {
      e.disposeControllers();
    }
    _entries.clear();
    for (final t in _debounceTimers.values) {
      t.cancel();
    }
    _debounceTimers.clear();
    _pendingChains.clear();

    final task = response.task;

    _kitResults
      ..clear()
      ..addEntries(response.myKitResults
          .map((r) => MapEntry(kitKey(r.slotId, r.kitId), r)));

    // Pull not_found entries aside — they don't belong to any (slot, article)
    // pair and need a separate key in the entries map.
    final notFoundResults = <MyResult>[];
    final regularResults = <MyResult>[];
    for (final r in response.myResults) {
      if (r.notFound) {
        notFoundResults.add(r);
      } else {
        regularResults.add(r);
      }
    }
    final myByPair = <String, MyResult>{
      for (final r in regularResults)
        CountEntry.pairKeyFor(r.slotId ?? -1, r.articleId): r,
    };

    String fmtQty(double q) =>
        q == q.truncateToDouble() ? q.toInt().toString() : q.toString();

    if (response.layout == WorkOrderLayout.slotsFirst) {
      for (final slot in response.slots) {
        for (final art in slot.preloadedArticles) {
          final pair = CountEntry.pairKeyFor(slot.id, art.articleId);
          final my = myByPair.remove(pair);
          _entries[pair] = CountEntry(
            slotId: slot.id,
            slotCode: slot.code,
            slotDenominacion: slot.denominacion,
            slotDependency: slot.dependency,
            articleId: art.articleId,
            skuCode: art.skuCode,
            shortDesc: art.shortDesc,
            currentQuantity: art.currentQuantity,
            remoteId: my?.id,
            isUnexpected: my?.isUnexpected ?? false,
            reportedQuantity: my?.quantity,
            reportedNotes: my?.notes,
            reportedAt: my?.countedAt,
            initialQuantityText: my != null && my.quantity != null
                ? fmtQty(my.quantity!)
                : (task.isInformed && art.currentQuantity != null
                    ? fmtQty(art.currentQuantity!)
                    : ''),
            initialNotesText: my?.notes ?? '',
          );
        }
      }
    } else if (response.layout == WorkOrderLayout.articlesFirst) {
      for (final art in response.articles) {
        for (final slot in art.preloadedSlots) {
          final pair = CountEntry.pairKeyFor(slot.slotId, art.id);
          final my = myByPair.remove(pair);
          _entries[pair] = CountEntry(
            slotId: slot.slotId,
            slotCode: slot.slotCode,
            slotDenominacion: slot.slotDenominacion,
            articleId: art.id,
            skuCode: art.skuCode,
            shortDesc: art.shortDesc,
            currentQuantity: slot.currentQuantity,
            remoteId: my?.id,
            isUnexpected: my?.isUnexpected ?? false,
            reportedQuantity: my?.quantity,
            reportedNotes: my?.notes,
            reportedAt: my?.countedAt,
            initialQuantityText: my != null && my.quantity != null
                ? fmtQty(my.quantity!)
                : (task.isInformed && slot.currentQuantity != null
                    ? fmtQty(slot.currentQuantity!)
                    : ''),
            initialNotesText: my?.notes ?? '',
          );
        }
      }
    }
    // `pairs` layout has no pre-built entries — they are created on demand
    // through the "Registrar hallazgo" modal.

    // Whatever remains in myByPair was either an unexpected item or an entry
    // for a pair not present in the current planning view (e.g. the operator
    // recorded a finding in a previous session). Surface them as standalone
    // entries — the layout widgets render them separately.
    for (final my in myByPair.values) {
      final slotId = my.slotId;
      if (slotId == null) continue;
      final pair = CountEntry.pairKeyFor(slotId, my.articleId);
      final slotInfo = _lookupSlot(response, slotId);
      final articleInfo = _lookupArticle(response, my.articleId);
      _entries[pair] = CountEntry(
        slotId: slotId,
        slotCode: slotInfo?.code ?? '#$slotId',
        slotDenominacion: slotInfo?.denominacion,
        slotDependency: slotInfo?.dependency,
        articleId: my.articleId,
        skuCode: articleInfo?.skuCode ?? '#${my.articleId}',
        shortDesc: articleInfo?.shortDesc ?? '',
        currentQuantity: null,
        remoteId: my.id,
        isUnexpected: my.isUnexpected,
        reportedQuantity: my.quantity,
        reportedNotes: my.notes,
        reportedAt: my.countedAt,
        initialQuantityText: my.quantity != null ? fmtQty(my.quantity!) : '',
        initialNotesText: my.notes ?? '',
      );
    }

    // Hydrate not_found entries: one per article-level "not found" marker.
    for (final my in notFoundResults) {
      final articleInfo = _lookupArticle(response, my.articleId);
      final key = CountEntry.notFoundKey(my.articleId);
      _entries[key] = CountEntry(
        slotId: null,
        slotCode: null,
        articleId: my.articleId,
        skuCode: articleInfo?.skuCode ?? '#${my.articleId}',
        shortDesc: articleInfo?.shortDesc ?? '',
        remoteId: my.id,
        notFound: true,
        reportedNotes: my.notes,
        reportedAt: my.countedAt,
        initialNotesText: my.notes ?? '',
      );
    }

    notifyListeners();
  }

  WorkOrderSlot? _lookupSlot(WorkOrderResponse response, int slotId) {
    for (final s in response.slots) {
      if (s.id == slotId) return s;
    }
    return null;
  }

  WorkOrderArticle? _lookupArticle(WorkOrderResponse response, int articleId) {
    for (final a in response.articles) {
      if (a.id == articleId) return a;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Edit + persist
  // ---------------------------------------------------------------------------

  /// Called by [CountEntry] consumers whenever the quantity or notes field
  /// changes. Schedules a debounced POST /results.
  void scheduleSave(CountEntry entry) {
    if (_disposed) return;
    if (!entry.included) return;
    entry.saving = true;
    entry.saveError = null;
    notifyListeners();

    _debounceTimers[entry.pairKey]?.cancel();
    _debounceTimers[entry.pairKey] = Timer(
      const Duration(milliseconds: kInventoryDebounceMs),
      () => _enqueue(entry, _persist),
    );
  }

  /// Toggles inclusion. When transitioning from included → excluded on a
  /// persisted entry, fires a DELETE.
  Future<void> toggleIncluded(CountEntry entry, bool nowIncluded) async {
    if (_disposed) return;
    entry.included = nowIncluded;
    if (!nowIncluded) {
      // Cancel any pending debounce — we'll delete instead of upserting.
      _debounceTimers.remove(entry.pairKey)?.cancel();
      if (entry.remoteId != null) {
        entry.saving = true;
        entry.saveError = null;
        notifyListeners();
        await _enqueue(entry, _delete);
      } else {
        // Maybe a POST is in flight that hasn't returned the remoteId yet:
        // chain a delete after it finishes.
        if (_pendingChains.containsKey(entry.pairKey)) {
          await _enqueue(entry, (e) async {
            if (e.remoteId != null) await _delete(e);
          });
        } else {
          notifyListeners();
        }
      }
    } else {
      notifyListeners();
    }
  }

  /// Persists a finding triggered by the "found item" modal. Used directly
  /// (no debounce) because the operator just confirmed the action.
  ///
  /// If a [CountEntry] already exists for the same `(slotId, articleId)` it is
  /// updated and re-persisted (the backend upserts idempotently).
  Future<CountEntry> registerUnexpected({
    required int slotId,
    required String slotCode,
    String? slotDenominacion,
    String? slotDependency,
    required int articleId,
    required String skuCode,
    required String shortDesc,
    required double quantity,
    String? notes,
  }) async {
    final pair = CountEntry.pairKeyFor(slotId, articleId);
    String fmtQty(double q) =>
        q == q.truncateToDouble() ? q.toInt().toString() : q.toString();

    CountEntry? entry = _entries[pair];
    if (entry == null) {
      entry = CountEntry(
        slotId: slotId,
        slotCode: slotCode,
        slotDenominacion: slotDenominacion,
        slotDependency: slotDependency,
        articleId: articleId,
        skuCode: skuCode,
        shortDesc: shortDesc,
        initialQuantityText: fmtQty(quantity),
        initialNotesText: notes ?? '',
      );
      _entries[pair] = entry;
    } else {
      entry.quantityController.text = fmtQty(quantity);
      entry.notesController.text = notes ?? '';
      entry.included = true;
    }
    entry.saving = true;
    entry.saveError = null;
    entry.showNotes = (notes ?? '').isNotEmpty;
    notifyListeners();

    await _enqueue(entry, _persist);
    return entry;
  }

  /// Marks an article as "not found anywhere in the warehouse" (SPEC-018).
  ///
  /// Posts `POST /results` with `{ article_id, not_found: true, notes? }` and
  /// stores a synthetic [CountEntry] keyed by [CountEntry.notFoundKey] (no
  /// slotId, no quantity). The backend rejects this branch when the task is
  /// not `article_scope = specific`; callers should only expose the action in
  /// the layouts that match.
  Future<CountEntry> reportNotFound({
    required int articleId,
    required String skuCode,
    required String shortDesc,
    String? notes,
  }) async {
    final key = CountEntry.notFoundKey(articleId);
    CountEntry? entry = _entries[key];
    if (entry == null) {
      entry = CountEntry(
        articleId: articleId,
        skuCode: skuCode,
        shortDesc: shortDesc,
        notFound: true,
        initialNotesText: notes ?? '',
      );
      _entries[key] = entry;
    } else {
      entry.notFound = true;
      entry.notesController.text = notes ?? '';
    }
    entry.saving = true;
    entry.saveError = null;
    notifyListeners();

    await _enqueue(entry, _persistNotFound);
    return entry;
  }

  /// Removes any entry completely — DELETEs the result on the backend (if it
  /// was ever persisted) and drops it from the in-memory map.
  /// Intended for unexpected entries the operator added by mistake.
  Future<void> deleteEntry(CountEntry entry) async {
    final key = entry.pairKey;
    _debounceTimers.remove(key)?.cancel();
    if (entry.remoteId != null) {
      entry.saving = true;
      entry.saveError = null;
      notifyListeners();
      await _enqueue(entry, _delete);
    }
    if (entry.saveError == null) {
      _entries.remove(key);
      entry.disposeControllers();
      _safeNotify();
    }
  }

  /// Reverses a "not found" marker — DELETEs the result and drops the entry
  /// from the in-memory map so the UI goes back to the regular state.
  Future<void> unmarkNotFound(CountEntry entry) async {
    if (!entry.notFound) return;
    final key = entry.pairKey;
    _debounceTimers.remove(key)?.cancel();
    if (entry.remoteId != null) {
      entry.saving = true;
      entry.saveError = null;
      notifyListeners();
      await _enqueue(entry, _delete);
    }
    // Whether the DELETE succeeded (remoteId set to null) or there was nothing
    // to delete, drop the synthetic entry. If the request failed mid-flight
    // (saveError != null) keep the entry so the operator can retry.
    if (entry.saveError == null) {
      _entries.remove(key);
      entry.disposeControllers();
      _safeNotify();
    }
  }

  /// Waits for all in-flight debounce timers + pending requests to settle.
  /// Called before [submit] so no edits are lost.
  Future<void> flushPending() async {
    // Drain debounce timers immediately.
    final timers = List<MapEntry<String, Timer>>.from(_debounceTimers.entries);
    for (final t in timers) {
      t.value.cancel();
      _debounceTimers.remove(t.key);
      final entry = _entries[t.key];
      if (entry != null && entry.included) {
        await _enqueue(entry, _persist);
      }
    }
    // Then await every pending chain.
    final chains = List<Future<void>>.from(_pendingChains.values);
    await Future.wait(chains);
  }

  // ---------------------------------------------------------------------------
  // Request chain helpers
  // ---------------------------------------------------------------------------

  Future<void> _enqueue(
      CountEntry entry, Future<void> Function(CountEntry) op) async {
    final key = entry.pairKey;
    final previous = _pendingChains[key] ?? Future.value();
    final next = previous.then((_) => op(entry)).whenComplete(() {
      if (identical(_pendingChains[key], _markerForCurrentChain(key))) {
        _pendingChains.remove(key);
      }
    });
    _pendingChains[key] = next;
    _markChain(key, next);
    try {
      await next;
    } catch (_) {
      // Errors surface on entry.saveError; do not bubble up here.
    }
  }

  // Tracks the *latest* future for a chain key so the whenComplete cleanup
  // only removes the entry if nothing newer replaced it.
  final Map<String, Future<void>> _chainMarkers = {};
  void _markChain(String key, Future<void> f) {
    _chainMarkers[key] = f;
  }

  Future<void>? _markerForCurrentChain(String key) => _chainMarkers[key];

  Future<void> _persist(CountEntry entry) async {
    if (!entry.included) return;
    // SPEC-018 not_found entries take a different code path; they are never
    // persisted by quantity/notes debounces.
    if (entry.notFound || entry.slotId == null) return;
    final text = entry.quantityController.text.trim();
    final qty = double.tryParse(text);
    if (text.isEmpty || qty == null || qty < 0) {
      // Invalid input — keep the entry as "needs attention" but do not POST.
      entry.saving = false;
      entry.saveError = text.isEmpty
          ? 'Ingresa una cantidad válida'
          : 'Cantidad inválida (>= 0)';
      _safeNotify();
      return;
    }
    final body = <String, dynamic>{
      'slot_id': entry.slotId,
      'article_id': entry.articleId,
      'quantity': qty,
    };
    final notes = entry.notesController.text.trim();
    if (notes.isNotEmpty) body['notes'] = notes;

    try {
      final response = await GetHttpClientCustom().postJsonDio(
        context: _context,
        urlPath: 'api/v1/sga/inventory-tasks/$taskId/results',
        jsonData: body,
        loader: false,
      );
      final raw = response?.data;
      final parsed = raw is String ? jsonDecode(raw) : raw;
      final data = (parsed is Map && parsed['data'] is Map)
          ? Map<String, dynamic>.from(parsed['data'] as Map)
          : <String, dynamic>{};
      entry.remoteId = (data['id'] as num?)?.toInt() ?? entry.remoteId;
      entry.isUnexpected = data['is_unexpected'] == true;
      entry.reportedQuantity = qty;
      entry.reportedNotes = notes.isEmpty ? null : notes;
      entry.reportedAt = parseServerDate(data['counted_at']) ?? DateTime.now();
      entry.saving = false;
      entry.saveError = null;
    } on DioException catch (e) {
      entry.saving = false;
      entry.saveError = errorMessage(e)?.toString() ?? 'Error guardando';
    } catch (e) {
      entry.saving = false;
      entry.saveError = e.toString();
    }
    _safeNotify();
  }

  Future<void> _persistNotFound(CountEntry entry) async {
    if (!entry.notFound) return;
    final body = <String, dynamic>{
      'article_id': entry.articleId,
      'not_found': true,
    };
    final notes = entry.notesController.text.trim();
    if (notes.isNotEmpty) body['notes'] = notes;
    try {
      final response = await GetHttpClientCustom().postJsonDio(
        context: _context,
        urlPath: 'api/v1/sga/inventory-tasks/$taskId/results',
        jsonData: body,
        loader: false,
      );
      final raw = response?.data;
      final parsed = raw is String ? jsonDecode(raw) : raw;
      final data = (parsed is Map && parsed['data'] is Map)
          ? Map<String, dynamic>.from(parsed['data'] as Map)
          : <String, dynamic>{};
      entry.remoteId = (data['id'] as num?)?.toInt() ?? entry.remoteId;
      entry.reportedNotes = notes.isEmpty ? null : notes;
      entry.reportedAt = parseServerDate(data['counted_at']) ?? DateTime.now();
      entry.saving = false;
      entry.saveError = null;
    } on DioException catch (e) {
      entry.saving = false;
      entry.saveError =
          errorMessage(e)?.toString() ?? 'Error marcando no encontrado';
    } catch (e) {
      entry.saving = false;
      entry.saveError = e.toString();
    }
    _safeNotify();
  }

  Future<void> _delete(CountEntry entry) async {
    final remoteId = entry.remoteId;
    if (remoteId == null) {
      entry.saving = false;
      _safeNotify();
      return;
    }
    try {
      await GetHttpClientCustom().deleteDio(
        context: _context,
        urlPath: 'api/v1/sga/inventory-tasks/$taskId/results/$remoteId',
        loader: false,
      );
      entry.remoteId = null;
      entry.isUnexpected = false;
      entry.reportedQuantity = null;
      entry.reportedNotes = null;
      entry.reportedAt = null;
      entry.saving = false;
      entry.saveError = null;
    } on DioException catch (e) {
      entry.saving = false;
      entry.saveError = errorMessage(e)?.toString() ?? 'Error eliminando';
    } catch (e) {
      entry.saving = false;
      entry.saveError = e.toString();
    }
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // Kits (TOBALINA-1037)
  // ---------------------------------------------------------------------------

  /// Guarda (o actualiza) el conteo de un kit en un hueco:
  /// `POST /v1/sga/inventory-tasks/{id}/kit-results`. [isComplete] y
  /// [components] solo se envían si la tarea cuenta piezas. Lanza el error
  /// legible si falla.
  Future<MyKitResult> saveKitResult({
    required int slotId,
    required int kitId,
    int? kitStockId,
    required double quantity,
    bool? isComplete,
    Map<int, double>? components,
    String? notes,
  }) async {
    final body = <String, dynamic>{
      'slot_id': slotId,
      'kit_id': kitId,
      'quantity': quantity,
    };
    if (kitStockId != null) body['kit_stock_id'] = kitStockId;
    if (isComplete != null) body['is_complete'] = isComplete;
    if (components != null) {
      body['components'] = components.entries
          .map((e) => {'article_id': e.key, 'quantity': e.value})
          .toList();
    }
    if (notes != null && notes.trim().isNotEmpty) body['notes'] = notes.trim();

    try {
      final response = await GetHttpClientCustom().postJsonDio(
        context: _context,
        urlPath: 'api/v1/sga/inventory-tasks/$taskId/kit-results',
        jsonData: body,
        loader: false,
      );
      final raw = response?.data;
      final parsed = raw is String ? jsonDecode(raw) : raw;
      final data = (parsed is Map && parsed['data'] is Map)
          ? Map<String, dynamic>.from(parsed['data'] as Map)
          : <String, dynamic>{};
      final result = MyKitResult.fromJson({
        'slot_id': slotId,
        'kit_id': kitId,
        'kit_stock_id': kitStockId,
        'counted_quantity': quantity,
        'is_complete': isComplete,
        'components': body['components'],
        'notes': notes,
        'counted_at': DateTime.now().toIso8601String(),
        ...data,
      });
      _kitResults[kitKey(slotId, kitId)] = result;
      _safeNotify();
      return result;
    } on DioException catch (e) {
      throw errorMessage(e)?.toString() ?? 'Error guardando el conteo del kit';
    }
  }

  /// Borra un conteo de kit: `DELETE .../kit-results/{resultId}`.
  Future<void> deleteKitResult(MyKitResult result) async {
    try {
      await GetHttpClientCustom().deleteDio(
        context: _context,
        urlPath: 'api/v1/sga/inventory-tasks/$taskId/kit-results/${result.id}',
        loader: false,
      );
      _kitResults.remove(kitKey(result.slotId, result.kitId));
      _safeNotify();
    } on DioException catch (e) {
      throw errorMessage(e)?.toString() ?? 'Error eliminando el conteo';
    }
  }

  /// Retry hook for the UI error chip.
  Future<void> retryPersist(CountEntry entry) async {
    entry.saving = true;
    entry.saveError = null;
    notifyListeners();
    await _enqueue(entry, _persist);
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _debounceTimers.values) {
      t.cancel();
    }
    _debounceTimers.clear();
    for (final e in _entries.values) {
      e.disposeControllers();
    }
    _entries.clear();
    _kitResults.clear();
    super.dispose();
  }
}
