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
