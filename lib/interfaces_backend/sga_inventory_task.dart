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
  });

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

  WorkOrderResponse({
    required this.task,
    required this.layout,
    required this.slots,
    required this.articles,
    required this.myResults,
    this.searchableArticlesEndpoint,
    this.searchableSlotsEndpoint,
  });

  factory WorkOrderResponse.fromJson(Map<String, dynamic> json) {
    final taskJson = Map<String, dynamic>.from(json['task'] as Map? ?? {});
    final slotsJson = (json['slots'] as List?) ?? [];
    final articlesJson = (json['articles'] as List?) ?? [];
    final myResultsJson = (json['my_results'] as List?) ?? [];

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
