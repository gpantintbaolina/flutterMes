class IncidetsSga {
  final int? id;
  final int? articleInWarehouseId;
  final int? statusId;
  final String? description;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool? printedQr;
  final int? typeId;
  final num? currentTotal;
  final bool? isIncident;
  final Map<String, dynamic> extraData;

  IncidetsSga({
    required this.extraData,
    this.id,
    this.articleInWarehouseId,
    this.statusId,
    this.description,
    this.createdAt,
    this.updatedAt,
    this.printedQr,
    this.typeId,
    this.currentTotal,
    this.isIncident,
  });

  factory IncidetsSga.fromJson(Map<String, dynamic> json) {
    T? _pick<T>(List<String> keys) {
      for (final k in keys) {
        if (json.containsKey(k)) return json[k] as T?;
      }
      return null;
    }

    int? _toInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      return int.tryParse(v.toString());
    }

    num? _toNum(dynamic v) {
      if (v == null) return null;
      if (v is num) return v;
      return num.tryParse(v.toString());
    }

    bool? _toBool(dynamic v) {
      if (v == null) return null;
      if (v is bool) return v;
      if (v is num) return v != 0;
      final s = v.toString().toLowerCase();
      return s == 'true' || s == '1' || s == 'yes' || s == 'y';
    }

    DateTime? _toDate(dynamic v) {
      if (v == null) return null;
      if (v is DateTime) return v;
      if (v is int) {
        // Heuristic: >= 1e12 -> milliseconds, else seconds
        final ms = v > 1000000000000 ? v : v * 1000;
        return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: false);
      }
      final s = v.toString();
      return DateTime.tryParse(s);
    }

    return IncidetsSga(
      id: _toInt(_pick(['id'])),
      articleInWarehouseId: _toInt(_pick([
        'article_in_warehouse_id',
        'articleInWarehouseId',
      ])),
      statusId: _toInt(_pick(['status_id', 'statusId'])),
      description: _pick<String>(['description']),
      createdAt: _toDate(_pick(['created_at', 'createdAt'])),
      updatedAt: _toDate(_pick(['updated_at', 'updatedAt'])),
      printedQr: _toBool(_pick(['printed_qr', 'printedQr'])),
      typeId: _toInt(_pick(['type_id', 'typeId'])),
      currentTotal: _toNum(_pick(['currentTotal', 'current_total'])),
      isIncident: _toBool(_pick(['isIncident', 'is_incident'])),
      extraData: json,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'article_in_warehouse_id': articleInWarehouseId,
      'status_id': statusId,
      'description': description,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'printed_qr': printedQr,
      'type_id': typeId,
      'current_total': currentTotal,
      'is_incident': isIncident,
    };
  }

  IncidetsSga copyWith({
    int? id,
    int? articleInWarehouseId,
    int? statusId,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? printedQr,
    int? typeId,
    num? currentTotal,
    bool? isIncident,
  }) {
    return IncidetsSga(
      id: id ?? this.id,
      articleInWarehouseId: articleInWarehouseId ?? this.articleInWarehouseId,
      statusId: statusId ?? this.statusId,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      printedQr: printedQr ?? this.printedQr,
      typeId: typeId ?? this.typeId,
      currentTotal: currentTotal ?? this.currentTotal,
      isIncident: isIncident ?? this.isIncident,
      extraData: extraData,
    );
  }

  @override
  String toString() =>
      'IncidetsSga(id: ' +
      (id?.toString() ?? 'null') +
      ', articleInWarehouseId: ' +
      (articleInWarehouseId?.toString() ?? 'null') +
      ', statusId: ' +
      (statusId?.toString() ?? 'null') +
      ', description: ' +
      (description ?? 'null') +
      ', createdAt: ' +
      (createdAt?.toIso8601String() ?? 'null') +
      ', updatedAt: ' +
      (updatedAt?.toIso8601String() ?? 'null') +
      ', printedQr: ' +
      (printedQr?.toString() ?? 'null') +
      ', typeId: ' +
      (typeId?.toString() ?? 'null') +
      ', currentTotal: ' +
      (currentTotal?.toString() ?? 'null') +
      ', isIncident: ' +
      (isIncident?.toString() ?? 'null') +
      ')';
}
