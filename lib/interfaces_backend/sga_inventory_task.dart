import 'package:flutter/material.dart';

class InventoryTaskSummary {
  final int id;
  final int warehouseId;
  final String warehouseName;
  final String mode;
  final String status;
  final String? slotScope;
  final String? articleScope;
  final String? scheduledAt;
  final String? notes;
  final int slotsCount;
  final int articlesCount;
  final String? mySubmittedAt;

  InventoryTaskSummary({
    required this.id,
    required this.warehouseId,
    required this.warehouseName,
    required this.mode,
    required this.status,
    this.slotScope,
    this.articleScope,
    this.scheduledAt,
    this.notes,
    required this.slotsCount,
    required this.articlesCount,
    this.mySubmittedAt,
  });

  factory InventoryTaskSummary.fromJson(Map<String, dynamic> json) {
    return InventoryTaskSummary(
      id: json['id'] as int,
      warehouseId: (json['warehouse'] as Map?)?['id'] as int? ?? 0,
      warehouseName: (json['warehouse'] as Map?)?['name']?.toString() ?? '',
      mode: json['mode']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      slotScope: json['slot_scope']?.toString(),
      articleScope: json['article_scope']?.toString(),
      scheduledAt: json['scheduled_at']?.toString(),
      notes: json['notes']?.toString(),
      slotsCount: (json['slots_count'] as num?)?.toInt() ?? 0,
      articlesCount: (json['articles_count'] as num?)?.toInt() ?? 0,
      mySubmittedAt: json['my_submitted_at']?.toString(),
    );
  }
}

class WorkOrderTask {
  final int id;
  final String mode;
  final String slotScope;
  final String articleScope;
  final String status;
  final String? notes;
  final int warehouseId;
  final String warehouseName;
  final String? mySubmittedAt;

  /// TOBALINA-1037: qué se cuenta — `articles` | `kits` | `both`.
  final String itemScope;

  /// Si el operario valida pieza a pieza el contenido de cada kit.
  final bool countKitComponents;

  WorkOrderTask({
    required this.id,
    required this.mode,
    required this.slotScope,
    required this.articleScope,
    required this.status,
    this.notes,
    required this.warehouseId,
    required this.warehouseName,
    this.mySubmittedAt,
    this.itemScope = 'articles',
    this.countKitComponents = false,
  });

  bool get includesKits => itemScope == 'kits' || itemScope == 'both';
  bool get includesArticles => itemScope != 'kits';
  bool get isBlind => mode == 'blind';
  bool get isInformed => mode == 'informed';
  bool get isSubmitted => mySubmittedAt != null && mySubmittedAt!.isNotEmpty;

  factory WorkOrderTask.fromJson(Map<String, dynamic> json) {
    return WorkOrderTask(
      id: json['id'] as int,
      mode: json['mode']?.toString() ?? '',
      slotScope: json['slot_scope']?.toString() ?? '',
      articleScope: json['article_scope']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      notes: json['notes']?.toString(),
      warehouseId: (json['warehouse'] as Map?)?['id'] as int? ?? 0,
      warehouseName: (json['warehouse'] as Map?)?['name']?.toString() ?? '',
      mySubmittedAt: json['my_submitted_at']?.toString(),
      itemScope: (json['item_scope']?.toString() ?? '').isEmpty
          ? 'articles'
          : json['item_scope'].toString(),
      countKitComponents: json['count_kit_components'] == true ||
          json['count_kit_components'] == 1,
    );
  }
}

enum WorkOrderLayout { slotsFirst, articlesFirst, pairs }

WorkOrderLayout _parseLayout(String? raw) {
  switch (raw) {
    case 'articles_first':
      return WorkOrderLayout.articlesFirst;
    case 'pairs':
      return WorkOrderLayout.pairs;
    case 'slots_first':
    default:
      return WorkOrderLayout.slotsFirst;
  }
}

class WorkOrderResponse {
  final WorkOrderTask task;
  final WorkOrderLayout layout;
  final List<WorkOrderSlot> slots;
  final List<WorkOrderArticle> articles;
  final List<MyResult> myResults;
  final String? searchableArticlesEndpoint;
  final String? searchableSlotsEndpoint;

  /// TOBALINA-1037: lotes de kit a contar y conteos de kit del operario.
  final List<WorkOrderKit> kits;
  final List<MyKitResult> myKitResults;
  final String? searchableKitsEndpoint;

  WorkOrderResponse({
    required this.task,
    required this.layout,
    required this.slots,
    required this.articles,
    required this.myResults,
    this.searchableArticlesEndpoint,
    this.searchableSlotsEndpoint,
    this.kits = const [],
    this.myKitResults = const [],
    this.searchableKitsEndpoint,
  });

  factory WorkOrderResponse.fromJson(Map<String, dynamic> json) {
    final taskJson = Map<String, dynamic>.from(json['task'] as Map? ?? {});
    final slotsJson = (json['slots'] as List?) ?? [];
    final articlesJson = (json['articles'] as List?) ?? [];
    final myResultsJson = (json['my_results'] as List?) ?? [];
    final kitsJson = (json['kits'] as List?) ?? [];
    final myKitResultsJson = (json['my_kit_results'] as List?) ?? [];

    return WorkOrderResponse(
      task: WorkOrderTask.fromJson(taskJson),
      layout: _parseLayout(json['layout']?.toString()),
      slots: slotsJson
          .map((e) =>
              WorkOrderSlot.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      articles: articlesJson
          .map((e) =>
              WorkOrderArticle.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      myResults: myResultsJson
          .map((e) => MyResult.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      searchableArticlesEndpoint:
          json['available_articles_endpoint']?.toString(),
      searchableSlotsEndpoint: json['available_slots_endpoint']?.toString(),
      kits: kitsJson
          .whereType<Map>()
          .map((e) => WorkOrderKit.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      myKitResults: myKitResultsJson
          .whereType<Map>()
          .map((e) => MyKitResult.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      searchableKitsEndpoint: json['available_kits_endpoint']?.toString(),
    );
  }
}

class WorkOrderSlot {
  final int id;
  final String code;
  final String? denominacion;
  final String? dependency;
  final List<PreloadedArticle> preloadedArticles;

  WorkOrderSlot({
    required this.id,
    required this.code,
    this.denominacion,
    this.dependency,
    required this.preloadedArticles,
  });

  factory WorkOrderSlot.fromJson(Map<String, dynamic> json) {
    final preloadedJson = (json['preloaded_articles'] as List?) ?? [];
    return WorkOrderSlot(
      id: (json['id'] as num).toInt(),
      code: json['code']?.toString() ?? '',
      denominacion: json['denominacion']?.toString(),
      dependency: json['dependency']?.toString(),
      preloadedArticles: preloadedJson
          .map((e) =>
              PreloadedArticle.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class PreloadedArticle {
  final int articleId;
  final String skuCode;
  final String shortDesc;
  final double? currentQuantity;

  PreloadedArticle({
    required this.articleId,
    required this.skuCode,
    required this.shortDesc,
    this.currentQuantity,
  });

  factory PreloadedArticle.fromJson(Map<String, dynamic> json) {
    final rawQty = json['current_quantity'];
    return PreloadedArticle(
      articleId: (json['article_id'] as num).toInt(),
      skuCode: json['sku_code']?.toString() ?? '',
      shortDesc: json['short_desc']?.toString() ?? '',
      currentQuantity: rawQty != null ? (rawQty as num).toDouble() : null,
    );
  }
}

class WorkOrderArticle {
  final int id;
  final String skuCode;
  final String shortDesc;
  final List<PreloadedSlot> preloadedSlots;

  WorkOrderArticle({
    required this.id,
    required this.skuCode,
    required this.shortDesc,
    required this.preloadedSlots,
  });

  factory WorkOrderArticle.fromJson(Map<String, dynamic> json) {
    final preloadedJson = (json['preloaded_slots'] as List?) ?? [];
    return WorkOrderArticle(
      id: (json['id'] as num).toInt(),
      skuCode: json['sku_code']?.toString() ?? '',
      shortDesc: json['short_desc']?.toString() ?? '',
      preloadedSlots: preloadedJson
          .map((e) =>
              PreloadedSlot.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class PreloadedSlot {
  final int slotId;
  final String slotCode;
  final String? slotDenominacion;
  final double? currentQuantity;

  PreloadedSlot({
    required this.slotId,
    required this.slotCode,
    this.slotDenominacion,
    this.currentQuantity,
  });

  factory PreloadedSlot.fromJson(Map<String, dynamic> json) {
    final rawQty = json['current_quantity'];
    return PreloadedSlot(
      slotId: (json['slot_id'] as num).toInt(),
      slotCode: json['slot_code']?.toString() ?? '',
      slotDenominacion: json['slot_denominacion']?.toString(),
      currentQuantity: rawQty != null ? (rawQty as num).toDouble() : null,
    );
  }
}

class MyResult {
  final int id;

  /// Null when [notFound] is true — SPEC-018 branch where the operator
  /// declared the article doesn't exist in any slot of the warehouse.
  final int? slotId;
  final int articleId;

  /// Null when [notFound] is true.
  final double? quantity;
  final String? notes;
  final bool isUnexpected;
  final bool notFound;
  final DateTime? countedAt;

  MyResult({
    required this.id,
    this.slotId,
    required this.articleId,
    this.quantity,
    this.notes,
    required this.isUnexpected,
    this.notFound = false,
    this.countedAt,
  });

  factory MyResult.fromJson(Map<String, dynamic> json) {
    final rawCountedAt = json['counted_at']?.toString();
    final rawSlotId = json['slot_id'];
    final rawQuantity = json['quantity'];
    return MyResult(
      id: (json['id'] as num).toInt(),
      slotId: rawSlotId is num ? rawSlotId.toInt() : null,
      articleId: (json['article_id'] as num).toInt(),
      quantity: rawQuantity is num ? rawQuantity.toDouble() : null,
      notes: json['notes']?.toString(),
      isUnexpected: json['is_unexpected'] == true,
      notFound: json['not_found'] == true,
      countedAt: rawCountedAt != null && rawCountedAt.isNotEmpty
          ? DateTime.tryParse(rawCountedAt)
          : null,
    );
  }
}

// ─── Kits (TOBALINA-1037) ─────────────────────────────────────────────────────

double? _toDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

/// Fecha ISO del backend → DateTime (null si viene vacía o no es válida).
DateTime? parseServerDate(dynamic v) {
  final s = v?.toString() ?? '';
  return s.isEmpty ? null : DateTime.tryParse(s);
}

int? _toInt(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

/// `{article_id: qty}` (objeto JSON) o `[{article_id, quantity}]` → mapa.
Map<int, double> parseKitComponents(dynamic raw) {
  final out = <int, double>{};
  if (raw is Map) {
    raw.forEach((k, v) {
      final id = _toInt(k);
      final q = _toDouble(v);
      if (id != null && q != null) out[id] = q;
    });
  } else if (raw is List) {
    for (final c in raw.whereType<Map>()) {
      final id = _toInt(c['article_id']);
      final q = _toDouble(c['quantity']);
      if (id != null && q != null) out[id] = (out[id] ?? 0) + q;
    }
  }
  return out;
}

class KitRecipeItem {
  final int articleId;
  final String skuCode;
  final String shortDesc;
  final double quantityPerKit;

  KitRecipeItem({
    required this.articleId,
    required this.skuCode,
    required this.shortDesc,
    required this.quantityPerKit,
  });

  factory KitRecipeItem.fromJson(Map<String, dynamic> json) => KitRecipeItem(
        articleId: _toInt(json['article_id']) ?? 0,
        skuCode: json['sku_code']?.toString() ?? '',
        shortDesc: json['short_desc']?.toString() ?? '',
        quantityPerKit: _toDouble(json['quantity_per_kit']) ?? 0,
      );
}

/// Kit con su receta (`{id, name, sku_code, recipe}`), tal como lo devuelven
/// `work-order` (`kits[].kit`) y `searchable-kits`.
class InventoryKitInfo {
  final int id;
  final String name;
  final String skuCode;
  final List<KitRecipeItem> recipe;

  InventoryKitInfo({
    required this.id,
    required this.name,
    required this.skuCode,
    required this.recipe,
  });

  factory InventoryKitInfo.fromJson(Map<String, dynamic> json) =>
      InventoryKitInfo(
        id: _toInt(json['id']) ?? 0,
        name: json['name']?.toString() ?? '',
        skuCode: json['sku_code']?.toString() ?? '',
        recipe: ((json['recipe'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => KitRecipeItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

/// Lote de kit a contar (`work-order` → `kits[]`). Los campos `current*` e
/// [isIncomplete] solo vienen en modo informado.
class WorkOrderKit {
  final int kitStockId;
  final int kitId;
  final int slotId;
  final String slotCode;
  final String costCenter;
  final InventoryKitInfo kit;
  final double? currentQuantity;
  final Map<int, double>? currentComponents;
  final bool isIncomplete;

  WorkOrderKit({
    required this.kitStockId,
    required this.kitId,
    required this.slotId,
    required this.slotCode,
    required this.costCenter,
    required this.kit,
    this.currentQuantity,
    this.currentComponents,
    this.isIncomplete = false,
  });

  factory WorkOrderKit.fromJson(Map<String, dynamic> json) {
    final kitJson = json['kit'] is Map
        ? Map<String, dynamic>.from(json['kit'] as Map)
        : <String, dynamic>{'id': json['kit_id']};
    return WorkOrderKit(
      kitStockId: _toInt(json['kit_stock_id']) ?? 0,
      kitId: _toInt(json['kit_id']) ?? _toInt(kitJson['id']) ?? 0,
      slotId: _toInt(json['slot_id']) ?? 0,
      slotCode: json['slot_code']?.toString() ?? '',
      costCenter: json['cost_center']?.toString() ?? '',
      kit: InventoryKitInfo.fromJson(kitJson),
      currentQuantity: _toDouble(json['current_quantity']),
      currentComponents: json.containsKey('current_components')
          ? parseKitComponents(json['current_components'])
          : null,
      isIncomplete: json['is_incomplete'] == true,
    );
  }
}

/// Conteo de kit ya guardado por el operario (`my_kit_results[]` o respuesta
/// de `POST kit-results`).
class MyKitResult {
  final int id;
  final int slotId;
  final int kitId;
  final int? kitStockId;
  final double countedQuantity;
  final bool? isComplete;
  final Map<int, double>? components;
  final String? notes;
  final bool isUnexpected;

  /// Hora en que el servidor registró el conteo (`counted_at`/`updated_at`).
  final DateTime? countedAt;

  MyKitResult({
    required this.id,
    required this.slotId,
    required this.kitId,
    this.kitStockId,
    required this.countedQuantity,
    this.isComplete,
    this.components,
    this.notes,
    this.isUnexpected = false,
    this.countedAt,
  });

  factory MyKitResult.fromJson(Map<String, dynamic> json) => MyKitResult(
        id: _toInt(json['id']) ?? 0,
        slotId: _toInt(json['slot_id']) ?? 0,
        kitId: _toInt(json['kit_id']) ?? 0,
        kitStockId: _toInt(json['kit_stock_id']),
        countedQuantity: _toDouble(json['counted_quantity']) ?? 0,
        isComplete: json['is_complete'] == null
            ? null
            : (json['is_complete'] == true || json['is_complete'] == 1),
        components: json['components'] == null
            ? null
            : parseKitComponents(json['components']),
        notes: json['notes']?.toString(),
        isUnexpected:
            json['is_unexpected'] == true || json['is_unexpected'] == 1,
        countedAt: parseServerDate(json['counted_at'] ?? json['updated_at']),
      );
}

// Legacy model kept for backwards compatibility with SPEC-006 callers.
class WorkOrderItem {
  final int slotId;
  final String slotCode;
  final String? slotDenominacion;
  final String? dependency;
  final int articleId;
  final String skuCode;
  final String shortDesc;
  final double? currentQuantity;

  WorkOrderItem({
    required this.slotId,
    required this.slotCode,
    this.slotDenominacion,
    this.dependency,
    required this.articleId,
    required this.skuCode,
    required this.shortDesc,
    this.currentQuantity,
  });

  factory WorkOrderItem.fromJson(Map<String, dynamic> json) {
    final rawQty = json['current_quantity'];
    return WorkOrderItem(
      slotId: (json['slot_id'] as num).toInt(),
      slotCode: json['slot_code']?.toString() ?? '',
      slotDenominacion: json['slot_denominacion']?.toString(),
      dependency: json['dependency']?.toString(),
      articleId: (json['article_id'] as num).toInt(),
      skuCode: json['sku_code']?.toString() ?? '',
      shortDesc: json['short_desc']?.toString() ?? '',
      currentQuantity: rawQty != null ? (rawQty as num).toDouble() : null,
    );
  }
}

class InventoryProgress {
  final int totalAssigned;
  final int totalSubmitted;
  final List<Map<String, dynamic>> submittedUsers;
  final List<Map<String, dynamic>> pendingUsers;

  InventoryProgress({
    required this.totalAssigned,
    required this.totalSubmitted,
    required this.submittedUsers,
    required this.pendingUsers,
  });

  factory InventoryProgress.fromJson(Map<String, dynamic> json) {
    return InventoryProgress(
      totalAssigned: (json['total_assigned'] as num?)?.toInt() ?? 0,
      totalSubmitted: (json['total_submitted'] as num?)?.toInt() ?? 0,
      submittedUsers: (json['submitted_users'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
      pendingUsers: (json['pending_users'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
    );
  }
}

/// Mutable state per (slot, article) pair in the work order screen.
///
/// Used by [InventoryEntriesController] to persist incremental progress against
/// `POST /v1/sga/inventory-tasks/{id}/results` (debounced) and reflect saving
/// state in the UI.
class CountEntry {
  /// Null when [notFound] is true — the operator reported the article doesn't
  /// exist anywhere in the warehouse, so there's no slot to attach to.
  final int? slotId;
  final String? slotCode;
  final String? slotDenominacion;
  final String? slotDependency;
  final int articleId;
  final String skuCode;
  final String shortDesc;
  final double? currentQuantity;

  /// Server-side id from `sga_inventory_task_results`. Null while the entry
  /// has not been persisted yet (or after a successful DELETE).
  int? remoteId;

  /// Whether the operator wants to submit this entry. When toggled off on an
  /// already-persisted entry, the controller fires a DELETE.
  bool included;

  /// True if the backend flagged this entry as outside the task plan.
  bool isUnexpected;

  /// True for SPEC-018 entries: the operator searched the warehouse and the
  /// article wasn't physically anywhere. [slotId] is null and [currentQuantity]
  /// doesn't apply.
  bool notFound;

  /// True while a debounce timer is pending or a POST /results is in flight.
  bool saving;

  /// Last error from POST /results (null on success).
  String? saveError;

  /// Whether the notes field is expanded in the UI.
  bool showNotes;

  /// Último reporte confirmado por el servidor (lo que el operador ya ha
  /// enviado). Null mientras no hay nada guardado o tras un DELETE.
  double? reportedQuantity;
  String? reportedNotes;
  DateTime? reportedAt;

  /// Text controllers for the inline editors. The controller manages their
  /// lifecycle.
  final TextEditingController quantityController;
  final TextEditingController notesController;

  CountEntry({
    this.slotId,
    this.slotCode,
    this.slotDenominacion,
    this.slotDependency,
    required this.articleId,
    required this.skuCode,
    required this.shortDesc,
    this.currentQuantity,
    this.remoteId,
    this.included = true,
    this.isUnexpected = false,
    this.notFound = false,
    this.saving = false,
    this.saveError,
    this.showNotes = false,
    this.reportedQuantity,
    this.reportedNotes,
    this.reportedAt,
    String initialQuantityText = '',
    String initialNotesText = '',
  })  : quantityController = TextEditingController(text: initialQuantityText),
        notesController = TextEditingController(text: initialNotesText);

  /// Composite key under which the entry is stored in the controller map.
  ///
  /// - Regular and unexpected entries: `'<slotId>:<articleId>'`.
  /// - Not-found entries (SPEC-018): `'notfound:<articleId>'` — slotId is null.
  String get pairKey => notFound
      ? CountEntry.notFoundKey(articleId)
      : '${slotId ?? '?'}:$articleId';

  static String pairKeyFor(int slotId, int articleId) => '$slotId:$articleId';
  static String notFoundKey(int articleId) => 'notfound:$articleId';

  void disposeControllers() {
    quantityController.dispose();
    notesController.dispose();
  }
}
