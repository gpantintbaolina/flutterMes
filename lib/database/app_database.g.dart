// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $GmaoOrdersListTable extends GmaoOrdersList
    with TableInfo<$GmaoOrdersListTable, GmaoOrdersListData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GmaoOrdersListTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _orderIdMeta =
      const VerificationMeta('orderId');
  @override
  late final GeneratedColumn<int> orderId = GeneratedColumn<int>(
      'order_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _filterModeMeta =
      const VerificationMeta('filterMode');
  @override
  late final GeneratedColumn<String> filterMode = GeneratedColumn<String>(
      'filter_mode', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('app/list'));
  static const VerificationMeta _syncedAtMeta =
      const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
      'synced_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [orderId, payloadJson, filterMode, syncedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gmao_orders_list';
  @override
  VerificationContext validateIntegrity(Insertable<GmaoOrdersListData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('order_id')) {
      context.handle(_orderIdMeta,
          orderId.isAcceptableOrUnknown(data['order_id']!, _orderIdMeta));
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('filter_mode')) {
      context.handle(
          _filterModeMeta,
          filterMode.isAcceptableOrUnknown(
              data['filter_mode']!, _filterModeMeta));
    }
    if (data.containsKey('synced_at')) {
      context.handle(_syncedAtMeta,
          syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta));
    } else if (isInserting) {
      context.missing(_syncedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {orderId};
  @override
  GmaoOrdersListData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GmaoOrdersListData(
      orderId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_id'])!,
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      filterMode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}filter_mode'])!,
      syncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}synced_at'])!,
    );
  }

  @override
  $GmaoOrdersListTable createAlias(String alias) {
    return $GmaoOrdersListTable(attachedDatabase, alias);
  }
}

class GmaoOrdersListData extends DataClass
    implements Insertable<GmaoOrdersListData> {
  final int orderId;
  final String payloadJson;
  final String filterMode;
  final DateTime syncedAt;
  const GmaoOrdersListData(
      {required this.orderId,
      required this.payloadJson,
      required this.filterMode,
      required this.syncedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['order_id'] = Variable<int>(orderId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['filter_mode'] = Variable<String>(filterMode);
    map['synced_at'] = Variable<DateTime>(syncedAt);
    return map;
  }

  GmaoOrdersListCompanion toCompanion(bool nullToAbsent) {
    return GmaoOrdersListCompanion(
      orderId: Value(orderId),
      payloadJson: Value(payloadJson),
      filterMode: Value(filterMode),
      syncedAt: Value(syncedAt),
    );
  }

  factory GmaoOrdersListData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GmaoOrdersListData(
      orderId: serializer.fromJson<int>(json['orderId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      filterMode: serializer.fromJson<String>(json['filterMode']),
      syncedAt: serializer.fromJson<DateTime>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'orderId': serializer.toJson<int>(orderId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'filterMode': serializer.toJson<String>(filterMode),
      'syncedAt': serializer.toJson<DateTime>(syncedAt),
    };
  }

  GmaoOrdersListData copyWith(
          {int? orderId,
          String? payloadJson,
          String? filterMode,
          DateTime? syncedAt}) =>
      GmaoOrdersListData(
        orderId: orderId ?? this.orderId,
        payloadJson: payloadJson ?? this.payloadJson,
        filterMode: filterMode ?? this.filterMode,
        syncedAt: syncedAt ?? this.syncedAt,
      );
  GmaoOrdersListData copyWithCompanion(GmaoOrdersListCompanion data) {
    return GmaoOrdersListData(
      orderId: data.orderId.present ? data.orderId.value : this.orderId,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
      filterMode:
          data.filterMode.present ? data.filterMode.value : this.filterMode,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GmaoOrdersListData(')
          ..write('orderId: $orderId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('filterMode: $filterMode, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(orderId, payloadJson, filterMode, syncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GmaoOrdersListData &&
          other.orderId == this.orderId &&
          other.payloadJson == this.payloadJson &&
          other.filterMode == this.filterMode &&
          other.syncedAt == this.syncedAt);
}

class GmaoOrdersListCompanion extends UpdateCompanion<GmaoOrdersListData> {
  final Value<int> orderId;
  final Value<String> payloadJson;
  final Value<String> filterMode;
  final Value<DateTime> syncedAt;
  const GmaoOrdersListCompanion({
    this.orderId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.filterMode = const Value.absent(),
    this.syncedAt = const Value.absent(),
  });
  GmaoOrdersListCompanion.insert({
    this.orderId = const Value.absent(),
    required String payloadJson,
    this.filterMode = const Value.absent(),
    required DateTime syncedAt,
  })  : payloadJson = Value(payloadJson),
        syncedAt = Value(syncedAt);
  static Insertable<GmaoOrdersListData> custom({
    Expression<int>? orderId,
    Expression<String>? payloadJson,
    Expression<String>? filterMode,
    Expression<DateTime>? syncedAt,
  }) {
    return RawValuesInsertable({
      if (orderId != null) 'order_id': orderId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (filterMode != null) 'filter_mode': filterMode,
      if (syncedAt != null) 'synced_at': syncedAt,
    });
  }

  GmaoOrdersListCompanion copyWith(
      {Value<int>? orderId,
      Value<String>? payloadJson,
      Value<String>? filterMode,
      Value<DateTime>? syncedAt}) {
    return GmaoOrdersListCompanion(
      orderId: orderId ?? this.orderId,
      payloadJson: payloadJson ?? this.payloadJson,
      filterMode: filterMode ?? this.filterMode,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (orderId.present) {
      map['order_id'] = Variable<int>(orderId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (filterMode.present) {
      map['filter_mode'] = Variable<String>(filterMode.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GmaoOrdersListCompanion(')
          ..write('orderId: $orderId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('filterMode: $filterMode, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }
}

class $GmaoOrderDetailTable extends GmaoOrderDetail
    with TableInfo<$GmaoOrderDetailTable, GmaoOrderDetailData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GmaoOrderDetailTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _orderIdMeta =
      const VerificationMeta('orderId');
  @override
  late final GeneratedColumn<int> orderId = GeneratedColumn<int>(
      'order_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _downloadedAtMeta =
      const VerificationMeta('downloadedAt');
  @override
  late final GeneratedColumn<DateTime> downloadedAt = GeneratedColumn<DateTime>(
      'downloaded_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [orderId, payloadJson, downloadedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gmao_order_detail';
  @override
  VerificationContext validateIntegrity(
      Insertable<GmaoOrderDetailData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('order_id')) {
      context.handle(_orderIdMeta,
          orderId.isAcceptableOrUnknown(data['order_id']!, _orderIdMeta));
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
          _downloadedAtMeta,
          downloadedAt.isAcceptableOrUnknown(
              data['downloaded_at']!, _downloadedAtMeta));
    } else if (isInserting) {
      context.missing(_downloadedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {orderId};
  @override
  GmaoOrderDetailData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GmaoOrderDetailData(
      orderId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_id'])!,
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      downloadedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}downloaded_at'])!,
    );
  }

  @override
  $GmaoOrderDetailTable createAlias(String alias) {
    return $GmaoOrderDetailTable(attachedDatabase, alias);
  }
}

class GmaoOrderDetailData extends DataClass
    implements Insertable<GmaoOrderDetailData> {
  final int orderId;
  final String payloadJson;
  final DateTime downloadedAt;
  const GmaoOrderDetailData(
      {required this.orderId,
      required this.payloadJson,
      required this.downloadedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['order_id'] = Variable<int>(orderId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['downloaded_at'] = Variable<DateTime>(downloadedAt);
    return map;
  }

  GmaoOrderDetailCompanion toCompanion(bool nullToAbsent) {
    return GmaoOrderDetailCompanion(
      orderId: Value(orderId),
      payloadJson: Value(payloadJson),
      downloadedAt: Value(downloadedAt),
    );
  }

  factory GmaoOrderDetailData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GmaoOrderDetailData(
      orderId: serializer.fromJson<int>(json['orderId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      downloadedAt: serializer.fromJson<DateTime>(json['downloadedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'orderId': serializer.toJson<int>(orderId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'downloadedAt': serializer.toJson<DateTime>(downloadedAt),
    };
  }

  GmaoOrderDetailData copyWith(
          {int? orderId, String? payloadJson, DateTime? downloadedAt}) =>
      GmaoOrderDetailData(
        orderId: orderId ?? this.orderId,
        payloadJson: payloadJson ?? this.payloadJson,
        downloadedAt: downloadedAt ?? this.downloadedAt,
      );
  GmaoOrderDetailData copyWithCompanion(GmaoOrderDetailCompanion data) {
    return GmaoOrderDetailData(
      orderId: data.orderId.present ? data.orderId.value : this.orderId,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GmaoOrderDetailData(')
          ..write('orderId: $orderId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('downloadedAt: $downloadedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(orderId, payloadJson, downloadedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GmaoOrderDetailData &&
          other.orderId == this.orderId &&
          other.payloadJson == this.payloadJson &&
          other.downloadedAt == this.downloadedAt);
}

class GmaoOrderDetailCompanion extends UpdateCompanion<GmaoOrderDetailData> {
  final Value<int> orderId;
  final Value<String> payloadJson;
  final Value<DateTime> downloadedAt;
  const GmaoOrderDetailCompanion({
    this.orderId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.downloadedAt = const Value.absent(),
  });
  GmaoOrderDetailCompanion.insert({
    this.orderId = const Value.absent(),
    required String payloadJson,
    required DateTime downloadedAt,
  })  : payloadJson = Value(payloadJson),
        downloadedAt = Value(downloadedAt);
  static Insertable<GmaoOrderDetailData> custom({
    Expression<int>? orderId,
    Expression<String>? payloadJson,
    Expression<DateTime>? downloadedAt,
  }) {
    return RawValuesInsertable({
      if (orderId != null) 'order_id': orderId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
    });
  }

  GmaoOrderDetailCompanion copyWith(
      {Value<int>? orderId,
      Value<String>? payloadJson,
      Value<DateTime>? downloadedAt}) {
    return GmaoOrderDetailCompanion(
      orderId: orderId ?? this.orderId,
      payloadJson: payloadJson ?? this.payloadJson,
      downloadedAt: downloadedAt ?? this.downloadedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (orderId.present) {
      map['order_id'] = Variable<int>(orderId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GmaoOrderDetailCompanion(')
          ..write('orderId: $orderId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('downloadedAt: $downloadedAt')
          ..write(')'))
        .toString();
  }
}

class $GmaoStatusTable extends GmaoStatus
    with TableInfo<$GmaoStatusTable, GmaoStatusData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GmaoStatusTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _nameStatusMeta =
      const VerificationMeta('nameStatus');
  @override
  late final GeneratedColumn<String> nameStatus = GeneratedColumn<String>(
      'name_status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cachedAtMeta =
      const VerificationMeta('cachedAt');
  @override
  late final GeneratedColumn<DateTime> cachedAt = GeneratedColumn<DateTime>(
      'cached_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, nameStatus, cachedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gmao_status';
  @override
  VerificationContext validateIntegrity(Insertable<GmaoStatusData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name_status')) {
      context.handle(
          _nameStatusMeta,
          nameStatus.isAcceptableOrUnknown(
              data['name_status']!, _nameStatusMeta));
    } else if (isInserting) {
      context.missing(_nameStatusMeta);
    }
    if (data.containsKey('cached_at')) {
      context.handle(_cachedAtMeta,
          cachedAt.isAcceptableOrUnknown(data['cached_at']!, _cachedAtMeta));
    } else if (isInserting) {
      context.missing(_cachedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GmaoStatusData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GmaoStatusData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      nameStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name_status'])!,
      cachedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}cached_at'])!,
    );
  }

  @override
  $GmaoStatusTable createAlias(String alias) {
    return $GmaoStatusTable(attachedDatabase, alias);
  }
}

class GmaoStatusData extends DataClass implements Insertable<GmaoStatusData> {
  final int id;
  final String nameStatus;
  final DateTime cachedAt;
  const GmaoStatusData(
      {required this.id, required this.nameStatus, required this.cachedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name_status'] = Variable<String>(nameStatus);
    map['cached_at'] = Variable<DateTime>(cachedAt);
    return map;
  }

  GmaoStatusCompanion toCompanion(bool nullToAbsent) {
    return GmaoStatusCompanion(
      id: Value(id),
      nameStatus: Value(nameStatus),
      cachedAt: Value(cachedAt),
    );
  }

  factory GmaoStatusData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GmaoStatusData(
      id: serializer.fromJson<int>(json['id']),
      nameStatus: serializer.fromJson<String>(json['nameStatus']),
      cachedAt: serializer.fromJson<DateTime>(json['cachedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nameStatus': serializer.toJson<String>(nameStatus),
      'cachedAt': serializer.toJson<DateTime>(cachedAt),
    };
  }

  GmaoStatusData copyWith({int? id, String? nameStatus, DateTime? cachedAt}) =>
      GmaoStatusData(
        id: id ?? this.id,
        nameStatus: nameStatus ?? this.nameStatus,
        cachedAt: cachedAt ?? this.cachedAt,
      );
  GmaoStatusData copyWithCompanion(GmaoStatusCompanion data) {
    return GmaoStatusData(
      id: data.id.present ? data.id.value : this.id,
      nameStatus:
          data.nameStatus.present ? data.nameStatus.value : this.nameStatus,
      cachedAt: data.cachedAt.present ? data.cachedAt.value : this.cachedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GmaoStatusData(')
          ..write('id: $id, ')
          ..write('nameStatus: $nameStatus, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nameStatus, cachedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GmaoStatusData &&
          other.id == this.id &&
          other.nameStatus == this.nameStatus &&
          other.cachedAt == this.cachedAt);
}

class GmaoStatusCompanion extends UpdateCompanion<GmaoStatusData> {
  final Value<int> id;
  final Value<String> nameStatus;
  final Value<DateTime> cachedAt;
  const GmaoStatusCompanion({
    this.id = const Value.absent(),
    this.nameStatus = const Value.absent(),
    this.cachedAt = const Value.absent(),
  });
  GmaoStatusCompanion.insert({
    this.id = const Value.absent(),
    required String nameStatus,
    required DateTime cachedAt,
  })  : nameStatus = Value(nameStatus),
        cachedAt = Value(cachedAt);
  static Insertable<GmaoStatusData> custom({
    Expression<int>? id,
    Expression<String>? nameStatus,
    Expression<DateTime>? cachedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nameStatus != null) 'name_status': nameStatus,
      if (cachedAt != null) 'cached_at': cachedAt,
    });
  }

  GmaoStatusCompanion copyWith(
      {Value<int>? id, Value<String>? nameStatus, Value<DateTime>? cachedAt}) {
    return GmaoStatusCompanion(
      id: id ?? this.id,
      nameStatus: nameStatus ?? this.nameStatus,
      cachedAt: cachedAt ?? this.cachedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nameStatus.present) {
      map['name_status'] = Variable<String>(nameStatus.value);
    }
    if (cachedAt.present) {
      map['cached_at'] = Variable<DateTime>(cachedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GmaoStatusCompanion(')
          ..write('id: $id, ')
          ..write('nameStatus: $nameStatus, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }
}

class $GmaoPriorityTable extends GmaoPriority
    with TableInfo<$GmaoPriorityTable, GmaoPriorityData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GmaoPriorityTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _namePriorityMeta =
      const VerificationMeta('namePriority');
  @override
  late final GeneratedColumn<String> namePriority = GeneratedColumn<String>(
      'name_priority', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cachedAtMeta =
      const VerificationMeta('cachedAt');
  @override
  late final GeneratedColumn<DateTime> cachedAt = GeneratedColumn<DateTime>(
      'cached_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, namePriority, cachedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gmao_priority';
  @override
  VerificationContext validateIntegrity(Insertable<GmaoPriorityData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name_priority')) {
      context.handle(
          _namePriorityMeta,
          namePriority.isAcceptableOrUnknown(
              data['name_priority']!, _namePriorityMeta));
    } else if (isInserting) {
      context.missing(_namePriorityMeta);
    }
    if (data.containsKey('cached_at')) {
      context.handle(_cachedAtMeta,
          cachedAt.isAcceptableOrUnknown(data['cached_at']!, _cachedAtMeta));
    } else if (isInserting) {
      context.missing(_cachedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GmaoPriorityData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GmaoPriorityData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      namePriority: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name_priority'])!,
      cachedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}cached_at'])!,
    );
  }

  @override
  $GmaoPriorityTable createAlias(String alias) {
    return $GmaoPriorityTable(attachedDatabase, alias);
  }
}

class GmaoPriorityData extends DataClass
    implements Insertable<GmaoPriorityData> {
  final int id;
  final String namePriority;
  final DateTime cachedAt;
  const GmaoPriorityData(
      {required this.id, required this.namePriority, required this.cachedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name_priority'] = Variable<String>(namePriority);
    map['cached_at'] = Variable<DateTime>(cachedAt);
    return map;
  }

  GmaoPriorityCompanion toCompanion(bool nullToAbsent) {
    return GmaoPriorityCompanion(
      id: Value(id),
      namePriority: Value(namePriority),
      cachedAt: Value(cachedAt),
    );
  }

  factory GmaoPriorityData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GmaoPriorityData(
      id: serializer.fromJson<int>(json['id']),
      namePriority: serializer.fromJson<String>(json['namePriority']),
      cachedAt: serializer.fromJson<DateTime>(json['cachedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'namePriority': serializer.toJson<String>(namePriority),
      'cachedAt': serializer.toJson<DateTime>(cachedAt),
    };
  }

  GmaoPriorityData copyWith(
          {int? id, String? namePriority, DateTime? cachedAt}) =>
      GmaoPriorityData(
        id: id ?? this.id,
        namePriority: namePriority ?? this.namePriority,
        cachedAt: cachedAt ?? this.cachedAt,
      );
  GmaoPriorityData copyWithCompanion(GmaoPriorityCompanion data) {
    return GmaoPriorityData(
      id: data.id.present ? data.id.value : this.id,
      namePriority: data.namePriority.present
          ? data.namePriority.value
          : this.namePriority,
      cachedAt: data.cachedAt.present ? data.cachedAt.value : this.cachedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GmaoPriorityData(')
          ..write('id: $id, ')
          ..write('namePriority: $namePriority, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, namePriority, cachedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GmaoPriorityData &&
          other.id == this.id &&
          other.namePriority == this.namePriority &&
          other.cachedAt == this.cachedAt);
}

class GmaoPriorityCompanion extends UpdateCompanion<GmaoPriorityData> {
  final Value<int> id;
  final Value<String> namePriority;
  final Value<DateTime> cachedAt;
  const GmaoPriorityCompanion({
    this.id = const Value.absent(),
    this.namePriority = const Value.absent(),
    this.cachedAt = const Value.absent(),
  });
  GmaoPriorityCompanion.insert({
    this.id = const Value.absent(),
    required String namePriority,
    required DateTime cachedAt,
  })  : namePriority = Value(namePriority),
        cachedAt = Value(cachedAt);
  static Insertable<GmaoPriorityData> custom({
    Expression<int>? id,
    Expression<String>? namePriority,
    Expression<DateTime>? cachedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (namePriority != null) 'name_priority': namePriority,
      if (cachedAt != null) 'cached_at': cachedAt,
    });
  }

  GmaoPriorityCompanion copyWith(
      {Value<int>? id,
      Value<String>? namePriority,
      Value<DateTime>? cachedAt}) {
    return GmaoPriorityCompanion(
      id: id ?? this.id,
      namePriority: namePriority ?? this.namePriority,
      cachedAt: cachedAt ?? this.cachedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (namePriority.present) {
      map['name_priority'] = Variable<String>(namePriority.value);
    }
    if (cachedAt.present) {
      map['cached_at'] = Variable<DateTime>(cachedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GmaoPriorityCompanion(')
          ..write('id: $id, ')
          ..write('namePriority: $namePriority, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }
}

class $SyncQueueTable extends SyncQueue
    with TableInfo<$SyncQueueTable, SyncQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _orderIdMeta =
      const VerificationMeta('orderId');
  @override
  late final GeneratedColumn<int> orderId = GeneratedColumn<int>(
      'order_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
      'action', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _methodMeta = const VerificationMeta('method');
  @override
  late final GeneratedColumn<String> method = GeneratedColumn<String>(
      'method', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _urlPathMeta =
      const VerificationMeta('urlPath');
  @override
  late final GeneratedColumn<String> urlPath = GeneratedColumn<String>(
      'url_path', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bodyJsonMeta =
      const VerificationMeta('bodyJson');
  @override
  late final GeneratedColumn<String> bodyJson = GeneratedColumn<String>(
      'body_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _syncedAtMeta =
      const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
      'synced_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _errorMessageMeta =
      const VerificationMeta('errorMessage');
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
      'error_message', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _retryCountMeta =
      const VerificationMeta('retryCount');
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
      'retry_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        orderId,
        action,
        method,
        urlPath,
        bodyJson,
        createdAt,
        syncedAt,
        errorMessage,
        retryCount
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_queue';
  @override
  VerificationContext validateIntegrity(Insertable<SyncQueueData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('order_id')) {
      context.handle(_orderIdMeta,
          orderId.isAcceptableOrUnknown(data['order_id']!, _orderIdMeta));
    } else if (isInserting) {
      context.missing(_orderIdMeta);
    }
    if (data.containsKey('action')) {
      context.handle(_actionMeta,
          action.isAcceptableOrUnknown(data['action']!, _actionMeta));
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('method')) {
      context.handle(_methodMeta,
          method.isAcceptableOrUnknown(data['method']!, _methodMeta));
    } else if (isInserting) {
      context.missing(_methodMeta);
    }
    if (data.containsKey('url_path')) {
      context.handle(_urlPathMeta,
          urlPath.isAcceptableOrUnknown(data['url_path']!, _urlPathMeta));
    } else if (isInserting) {
      context.missing(_urlPathMeta);
    }
    if (data.containsKey('body_json')) {
      context.handle(_bodyJsonMeta,
          bodyJson.isAcceptableOrUnknown(data['body_json']!, _bodyJsonMeta));
    } else if (isInserting) {
      context.missing(_bodyJsonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('synced_at')) {
      context.handle(_syncedAtMeta,
          syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta));
    }
    if (data.containsKey('error_message')) {
      context.handle(
          _errorMessageMeta,
          errorMessage.isAcceptableOrUnknown(
              data['error_message']!, _errorMessageMeta));
    }
    if (data.containsKey('retry_count')) {
      context.handle(
          _retryCountMeta,
          retryCount.isAcceptableOrUnknown(
              data['retry_count']!, _retryCountMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncQueueData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      orderId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_id'])!,
      action: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}action'])!,
      method: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}method'])!,
      urlPath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}url_path'])!,
      bodyJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}body_json'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      syncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}synced_at']),
      errorMessage: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error_message']),
      retryCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}retry_count'])!,
    );
  }

  @override
  $SyncQueueTable createAlias(String alias) {
    return $SyncQueueTable(attachedDatabase, alias);
  }
}

class SyncQueueData extends DataClass implements Insertable<SyncQueueData> {
  final int id;
  final int orderId;
  final String action;
  final String method;
  final String urlPath;
  final String bodyJson;
  final DateTime createdAt;
  final DateTime? syncedAt;
  final String? errorMessage;
  final int retryCount;
  const SyncQueueData(
      {required this.id,
      required this.orderId,
      required this.action,
      required this.method,
      required this.urlPath,
      required this.bodyJson,
      required this.createdAt,
      this.syncedAt,
      this.errorMessage,
      required this.retryCount});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['order_id'] = Variable<int>(orderId);
    map['action'] = Variable<String>(action);
    map['method'] = Variable<String>(method);
    map['url_path'] = Variable<String>(urlPath);
    map['body_json'] = Variable<String>(bodyJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['retry_count'] = Variable<int>(retryCount);
    return map;
  }

  SyncQueueCompanion toCompanion(bool nullToAbsent) {
    return SyncQueueCompanion(
      id: Value(id),
      orderId: Value(orderId),
      action: Value(action),
      method: Value(method),
      urlPath: Value(urlPath),
      bodyJson: Value(bodyJson),
      createdAt: Value(createdAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      retryCount: Value(retryCount),
    );
  }

  factory SyncQueueData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncQueueData(
      id: serializer.fromJson<int>(json['id']),
      orderId: serializer.fromJson<int>(json['orderId']),
      action: serializer.fromJson<String>(json['action']),
      method: serializer.fromJson<String>(json['method']),
      urlPath: serializer.fromJson<String>(json['urlPath']),
      bodyJson: serializer.fromJson<String>(json['bodyJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'orderId': serializer.toJson<int>(orderId),
      'action': serializer.toJson<String>(action),
      'method': serializer.toJson<String>(method),
      'urlPath': serializer.toJson<String>(urlPath),
      'bodyJson': serializer.toJson<String>(bodyJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'retryCount': serializer.toJson<int>(retryCount),
    };
  }

  SyncQueueData copyWith(
          {int? id,
          int? orderId,
          String? action,
          String? method,
          String? urlPath,
          String? bodyJson,
          DateTime? createdAt,
          Value<DateTime?> syncedAt = const Value.absent(),
          Value<String?> errorMessage = const Value.absent(),
          int? retryCount}) =>
      SyncQueueData(
        id: id ?? this.id,
        orderId: orderId ?? this.orderId,
        action: action ?? this.action,
        method: method ?? this.method,
        urlPath: urlPath ?? this.urlPath,
        bodyJson: bodyJson ?? this.bodyJson,
        createdAt: createdAt ?? this.createdAt,
        syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
        errorMessage:
            errorMessage.present ? errorMessage.value : this.errorMessage,
        retryCount: retryCount ?? this.retryCount,
      );
  SyncQueueData copyWithCompanion(SyncQueueCompanion data) {
    return SyncQueueData(
      id: data.id.present ? data.id.value : this.id,
      orderId: data.orderId.present ? data.orderId.value : this.orderId,
      action: data.action.present ? data.action.value : this.action,
      method: data.method.present ? data.method.value : this.method,
      urlPath: data.urlPath.present ? data.urlPath.value : this.urlPath,
      bodyJson: data.bodyJson.present ? data.bodyJson.value : this.bodyJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      retryCount:
          data.retryCount.present ? data.retryCount.value : this.retryCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueData(')
          ..write('id: $id, ')
          ..write('orderId: $orderId, ')
          ..write('action: $action, ')
          ..write('method: $method, ')
          ..write('urlPath: $urlPath, ')
          ..write('bodyJson: $bodyJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('retryCount: $retryCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, orderId, action, method, urlPath,
      bodyJson, createdAt, syncedAt, errorMessage, retryCount);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncQueueData &&
          other.id == this.id &&
          other.orderId == this.orderId &&
          other.action == this.action &&
          other.method == this.method &&
          other.urlPath == this.urlPath &&
          other.bodyJson == this.bodyJson &&
          other.createdAt == this.createdAt &&
          other.syncedAt == this.syncedAt &&
          other.errorMessage == this.errorMessage &&
          other.retryCount == this.retryCount);
}

class SyncQueueCompanion extends UpdateCompanion<SyncQueueData> {
  final Value<int> id;
  final Value<int> orderId;
  final Value<String> action;
  final Value<String> method;
  final Value<String> urlPath;
  final Value<String> bodyJson;
  final Value<DateTime> createdAt;
  final Value<DateTime?> syncedAt;
  final Value<String?> errorMessage;
  final Value<int> retryCount;
  const SyncQueueCompanion({
    this.id = const Value.absent(),
    this.orderId = const Value.absent(),
    this.action = const Value.absent(),
    this.method = const Value.absent(),
    this.urlPath = const Value.absent(),
    this.bodyJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.retryCount = const Value.absent(),
  });
  SyncQueueCompanion.insert({
    this.id = const Value.absent(),
    required int orderId,
    required String action,
    required String method,
    required String urlPath,
    required String bodyJson,
    required DateTime createdAt,
    this.syncedAt = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.retryCount = const Value.absent(),
  })  : orderId = Value(orderId),
        action = Value(action),
        method = Value(method),
        urlPath = Value(urlPath),
        bodyJson = Value(bodyJson),
        createdAt = Value(createdAt);
  static Insertable<SyncQueueData> custom({
    Expression<int>? id,
    Expression<int>? orderId,
    Expression<String>? action,
    Expression<String>? method,
    Expression<String>? urlPath,
    Expression<String>? bodyJson,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? syncedAt,
    Expression<String>? errorMessage,
    Expression<int>? retryCount,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (orderId != null) 'order_id': orderId,
      if (action != null) 'action': action,
      if (method != null) 'method': method,
      if (urlPath != null) 'url_path': urlPath,
      if (bodyJson != null) 'body_json': bodyJson,
      if (createdAt != null) 'created_at': createdAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (errorMessage != null) 'error_message': errorMessage,
      if (retryCount != null) 'retry_count': retryCount,
    });
  }

  SyncQueueCompanion copyWith(
      {Value<int>? id,
      Value<int>? orderId,
      Value<String>? action,
      Value<String>? method,
      Value<String>? urlPath,
      Value<String>? bodyJson,
      Value<DateTime>? createdAt,
      Value<DateTime?>? syncedAt,
      Value<String?>? errorMessage,
      Value<int>? retryCount}) {
    return SyncQueueCompanion(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      action: action ?? this.action,
      method: method ?? this.method,
      urlPath: urlPath ?? this.urlPath,
      bodyJson: bodyJson ?? this.bodyJson,
      createdAt: createdAt ?? this.createdAt,
      syncedAt: syncedAt ?? this.syncedAt,
      errorMessage: errorMessage ?? this.errorMessage,
      retryCount: retryCount ?? this.retryCount,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (orderId.present) {
      map['order_id'] = Variable<int>(orderId.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (method.present) {
      map['method'] = Variable<String>(method.value);
    }
    if (urlPath.present) {
      map['url_path'] = Variable<String>(urlPath.value);
    }
    if (bodyJson.present) {
      map['body_json'] = Variable<String>(bodyJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueCompanion(')
          ..write('id: $id, ')
          ..write('orderId: $orderId, ')
          ..write('action: $action, ')
          ..write('method: $method, ')
          ..write('urlPath: $urlPath, ')
          ..write('bodyJson: $bodyJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('retryCount: $retryCount')
          ..write(')'))
        .toString();
  }
}

class $TelemetryEventsTable extends TelemetryEvents
    with TableInfo<$TelemetryEventsTable, TelemetryEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TelemetryEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _eventIdMeta =
      const VerificationMeta('eventId');
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
      'event_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _eventTypeMeta =
      const VerificationMeta('eventType');
  @override
  late final GeneratedColumn<String> eventType = GeneratedColumn<String>(
      'event_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
      'session_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<int> userId = GeneratedColumn<int>(
      'user_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _tenantMeta = const VerificationMeta('tenant');
  @override
  late final GeneratedColumn<String> tenant = GeneratedColumn<String>(
      'tenant', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _occurredAtMeta =
      const VerificationMeta('occurredAt');
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
      'occurred_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        eventId,
        eventType,
        sessionId,
        userId,
        tenant,
        payloadJson,
        occurredAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'telemetry_events';
  @override
  VerificationContext validateIntegrity(Insertable<TelemetryEvent> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('event_id')) {
      context.handle(_eventIdMeta,
          eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta));
    }
    if (data.containsKey('event_type')) {
      context.handle(_eventTypeMeta,
          eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta));
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    }
    if (data.containsKey('tenant')) {
      context.handle(_tenantMeta,
          tenant.isAcceptableOrUnknown(data['tenant']!, _tenantMeta));
    } else if (isInserting) {
      context.missing(_tenantMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
          _occurredAtMeta,
          occurredAt.isAcceptableOrUnknown(
              data['occurred_at']!, _occurredAtMeta));
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TelemetryEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TelemetryEvent(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      eventId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}event_id']),
      eventType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}event_type'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}session_id']),
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}user_id']),
      tenant: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tenant'])!,
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      occurredAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}occurred_at'])!,
    );
  }

  @override
  $TelemetryEventsTable createAlias(String alias) {
    return $TelemetryEventsTable(attachedDatabase, alias);
  }
}

class TelemetryEvent extends DataClass implements Insertable<TelemetryEvent> {
  final int id;

  /// UUID del evento: el backend deduplica por él cuando un lote se reenvía
  /// (p. ej. se guardó pero la respuesta no llegó). Nullable solo por las
  /// filas creadas antes de la versión 3; `flush` les asigna uno al enviar.
  final String? eventId;
  final String eventType;
  final String? sessionId;
  final int? userId;

  /// Tenant (URL base) al que pertenece el evento: solo se envía con un
  /// token de ese mismo tenant.
  final String tenant;
  final String payloadJson;
  final DateTime occurredAt;
  const TelemetryEvent(
      {required this.id,
      this.eventId,
      required this.eventType,
      this.sessionId,
      this.userId,
      required this.tenant,
      required this.payloadJson,
      required this.occurredAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || eventId != null) {
      map['event_id'] = Variable<String>(eventId);
    }
    map['event_type'] = Variable<String>(eventType);
    if (!nullToAbsent || sessionId != null) {
      map['session_id'] = Variable<String>(sessionId);
    }
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<int>(userId);
    }
    map['tenant'] = Variable<String>(tenant);
    map['payload_json'] = Variable<String>(payloadJson);
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    return map;
  }

  TelemetryEventsCompanion toCompanion(bool nullToAbsent) {
    return TelemetryEventsCompanion(
      id: Value(id),
      eventId: eventId == null && nullToAbsent
          ? const Value.absent()
          : Value(eventId),
      eventType: Value(eventType),
      sessionId: sessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionId),
      userId:
          userId == null && nullToAbsent ? const Value.absent() : Value(userId),
      tenant: Value(tenant),
      payloadJson: Value(payloadJson),
      occurredAt: Value(occurredAt),
    );
  }

  factory TelemetryEvent.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TelemetryEvent(
      id: serializer.fromJson<int>(json['id']),
      eventId: serializer.fromJson<String?>(json['eventId']),
      eventType: serializer.fromJson<String>(json['eventType']),
      sessionId: serializer.fromJson<String?>(json['sessionId']),
      userId: serializer.fromJson<int?>(json['userId']),
      tenant: serializer.fromJson<String>(json['tenant']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'eventId': serializer.toJson<String?>(eventId),
      'eventType': serializer.toJson<String>(eventType),
      'sessionId': serializer.toJson<String?>(sessionId),
      'userId': serializer.toJson<int?>(userId),
      'tenant': serializer.toJson<String>(tenant),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
    };
  }

  TelemetryEvent copyWith(
          {int? id,
          Value<String?> eventId = const Value.absent(),
          String? eventType,
          Value<String?> sessionId = const Value.absent(),
          Value<int?> userId = const Value.absent(),
          String? tenant,
          String? payloadJson,
          DateTime? occurredAt}) =>
      TelemetryEvent(
        id: id ?? this.id,
        eventId: eventId.present ? eventId.value : this.eventId,
        eventType: eventType ?? this.eventType,
        sessionId: sessionId.present ? sessionId.value : this.sessionId,
        userId: userId.present ? userId.value : this.userId,
        tenant: tenant ?? this.tenant,
        payloadJson: payloadJson ?? this.payloadJson,
        occurredAt: occurredAt ?? this.occurredAt,
      );
  TelemetryEvent copyWithCompanion(TelemetryEventsCompanion data) {
    return TelemetryEvent(
      id: data.id.present ? data.id.value : this.id,
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      userId: data.userId.present ? data.userId.value : this.userId,
      tenant: data.tenant.present ? data.tenant.value : this.tenant,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
      occurredAt:
          data.occurredAt.present ? data.occurredAt.value : this.occurredAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TelemetryEvent(')
          ..write('id: $id, ')
          ..write('eventId: $eventId, ')
          ..write('eventType: $eventType, ')
          ..write('sessionId: $sessionId, ')
          ..write('userId: $userId, ')
          ..write('tenant: $tenant, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('occurredAt: $occurredAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, eventId, eventType, sessionId, userId,
      tenant, payloadJson, occurredAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TelemetryEvent &&
          other.id == this.id &&
          other.eventId == this.eventId &&
          other.eventType == this.eventType &&
          other.sessionId == this.sessionId &&
          other.userId == this.userId &&
          other.tenant == this.tenant &&
          other.payloadJson == this.payloadJson &&
          other.occurredAt == this.occurredAt);
}

class TelemetryEventsCompanion extends UpdateCompanion<TelemetryEvent> {
  final Value<int> id;
  final Value<String?> eventId;
  final Value<String> eventType;
  final Value<String?> sessionId;
  final Value<int?> userId;
  final Value<String> tenant;
  final Value<String> payloadJson;
  final Value<DateTime> occurredAt;
  const TelemetryEventsCompanion({
    this.id = const Value.absent(),
    this.eventId = const Value.absent(),
    this.eventType = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.userId = const Value.absent(),
    this.tenant = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.occurredAt = const Value.absent(),
  });
  TelemetryEventsCompanion.insert({
    this.id = const Value.absent(),
    this.eventId = const Value.absent(),
    required String eventType,
    this.sessionId = const Value.absent(),
    this.userId = const Value.absent(),
    required String tenant,
    required String payloadJson,
    required DateTime occurredAt,
  })  : eventType = Value(eventType),
        tenant = Value(tenant),
        payloadJson = Value(payloadJson),
        occurredAt = Value(occurredAt);
  static Insertable<TelemetryEvent> custom({
    Expression<int>? id,
    Expression<String>? eventId,
    Expression<String>? eventType,
    Expression<String>? sessionId,
    Expression<int>? userId,
    Expression<String>? tenant,
    Expression<String>? payloadJson,
    Expression<DateTime>? occurredAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (eventId != null) 'event_id': eventId,
      if (eventType != null) 'event_type': eventType,
      if (sessionId != null) 'session_id': sessionId,
      if (userId != null) 'user_id': userId,
      if (tenant != null) 'tenant': tenant,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (occurredAt != null) 'occurred_at': occurredAt,
    });
  }

  TelemetryEventsCompanion copyWith(
      {Value<int>? id,
      Value<String?>? eventId,
      Value<String>? eventType,
      Value<String?>? sessionId,
      Value<int?>? userId,
      Value<String>? tenant,
      Value<String>? payloadJson,
      Value<DateTime>? occurredAt}) {
    return TelemetryEventsCompanion(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      eventType: eventType ?? this.eventType,
      sessionId: sessionId ?? this.sessionId,
      userId: userId ?? this.userId,
      tenant: tenant ?? this.tenant,
      payloadJson: payloadJson ?? this.payloadJson,
      occurredAt: occurredAt ?? this.occurredAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<int>(userId.value);
    }
    if (tenant.present) {
      map['tenant'] = Variable<String>(tenant.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TelemetryEventsCompanion(')
          ..write('id: $id, ')
          ..write('eventId: $eventId, ')
          ..write('eventType: $eventType, ')
          ..write('sessionId: $sessionId, ')
          ..write('userId: $userId, ')
          ..write('tenant: $tenant, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('occurredAt: $occurredAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $GmaoOrdersListTable gmaoOrdersList = $GmaoOrdersListTable(this);
  late final $GmaoOrderDetailTable gmaoOrderDetail =
      $GmaoOrderDetailTable(this);
  late final $GmaoStatusTable gmaoStatus = $GmaoStatusTable(this);
  late final $GmaoPriorityTable gmaoPriority = $GmaoPriorityTable(this);
  late final $SyncQueueTable syncQueue = $SyncQueueTable(this);
  late final $TelemetryEventsTable telemetryEvents =
      $TelemetryEventsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        gmaoOrdersList,
        gmaoOrderDetail,
        gmaoStatus,
        gmaoPriority,
        syncQueue,
        telemetryEvents
      ];
}

typedef $$GmaoOrdersListTableCreateCompanionBuilder = GmaoOrdersListCompanion
    Function({
  Value<int> orderId,
  required String payloadJson,
  Value<String> filterMode,
  required DateTime syncedAt,
});
typedef $$GmaoOrdersListTableUpdateCompanionBuilder = GmaoOrdersListCompanion
    Function({
  Value<int> orderId,
  Value<String> payloadJson,
  Value<String> filterMode,
  Value<DateTime> syncedAt,
});

class $$GmaoOrdersListTableFilterComposer
    extends Composer<_$AppDatabase, $GmaoOrdersListTable> {
  $$GmaoOrdersListTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get orderId => $composableBuilder(
      column: $table.orderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get filterMode => $composableBuilder(
      column: $table.filterMode, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnFilters(column));
}

class $$GmaoOrdersListTableOrderingComposer
    extends Composer<_$AppDatabase, $GmaoOrdersListTable> {
  $$GmaoOrdersListTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get orderId => $composableBuilder(
      column: $table.orderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get filterMode => $composableBuilder(
      column: $table.filterMode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnOrderings(column));
}

class $$GmaoOrdersListTableAnnotationComposer
    extends Composer<_$AppDatabase, $GmaoOrdersListTable> {
  $$GmaoOrdersListTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get orderId =>
      $composableBuilder(column: $table.orderId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => column);

  GeneratedColumn<String> get filterMode => $composableBuilder(
      column: $table.filterMode, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$GmaoOrdersListTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GmaoOrdersListTable,
    GmaoOrdersListData,
    $$GmaoOrdersListTableFilterComposer,
    $$GmaoOrdersListTableOrderingComposer,
    $$GmaoOrdersListTableAnnotationComposer,
    $$GmaoOrdersListTableCreateCompanionBuilder,
    $$GmaoOrdersListTableUpdateCompanionBuilder,
    (
      GmaoOrdersListData,
      BaseReferences<_$AppDatabase, $GmaoOrdersListTable, GmaoOrdersListData>
    ),
    GmaoOrdersListData,
    PrefetchHooks Function()> {
  $$GmaoOrdersListTableTableManager(
      _$AppDatabase db, $GmaoOrdersListTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GmaoOrdersListTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GmaoOrdersListTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GmaoOrdersListTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> orderId = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<String> filterMode = const Value.absent(),
            Value<DateTime> syncedAt = const Value.absent(),
          }) =>
              GmaoOrdersListCompanion(
            orderId: orderId,
            payloadJson: payloadJson,
            filterMode: filterMode,
            syncedAt: syncedAt,
          ),
          createCompanionCallback: ({
            Value<int> orderId = const Value.absent(),
            required String payloadJson,
            Value<String> filterMode = const Value.absent(),
            required DateTime syncedAt,
          }) =>
              GmaoOrdersListCompanion.insert(
            orderId: orderId,
            payloadJson: payloadJson,
            filterMode: filterMode,
            syncedAt: syncedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$GmaoOrdersListTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GmaoOrdersListTable,
    GmaoOrdersListData,
    $$GmaoOrdersListTableFilterComposer,
    $$GmaoOrdersListTableOrderingComposer,
    $$GmaoOrdersListTableAnnotationComposer,
    $$GmaoOrdersListTableCreateCompanionBuilder,
    $$GmaoOrdersListTableUpdateCompanionBuilder,
    (
      GmaoOrdersListData,
      BaseReferences<_$AppDatabase, $GmaoOrdersListTable, GmaoOrdersListData>
    ),
    GmaoOrdersListData,
    PrefetchHooks Function()>;
typedef $$GmaoOrderDetailTableCreateCompanionBuilder = GmaoOrderDetailCompanion
    Function({
  Value<int> orderId,
  required String payloadJson,
  required DateTime downloadedAt,
});
typedef $$GmaoOrderDetailTableUpdateCompanionBuilder = GmaoOrderDetailCompanion
    Function({
  Value<int> orderId,
  Value<String> payloadJson,
  Value<DateTime> downloadedAt,
});

class $$GmaoOrderDetailTableFilterComposer
    extends Composer<_$AppDatabase, $GmaoOrderDetailTable> {
  $$GmaoOrderDetailTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get orderId => $composableBuilder(
      column: $table.orderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get downloadedAt => $composableBuilder(
      column: $table.downloadedAt, builder: (column) => ColumnFilters(column));
}

class $$GmaoOrderDetailTableOrderingComposer
    extends Composer<_$AppDatabase, $GmaoOrderDetailTable> {
  $$GmaoOrderDetailTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get orderId => $composableBuilder(
      column: $table.orderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get downloadedAt => $composableBuilder(
      column: $table.downloadedAt,
      builder: (column) => ColumnOrderings(column));
}

class $$GmaoOrderDetailTableAnnotationComposer
    extends Composer<_$AppDatabase, $GmaoOrderDetailTable> {
  $$GmaoOrderDetailTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get orderId =>
      $composableBuilder(column: $table.orderId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => column);

  GeneratedColumn<DateTime> get downloadedAt => $composableBuilder(
      column: $table.downloadedAt, builder: (column) => column);
}

class $$GmaoOrderDetailTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GmaoOrderDetailTable,
    GmaoOrderDetailData,
    $$GmaoOrderDetailTableFilterComposer,
    $$GmaoOrderDetailTableOrderingComposer,
    $$GmaoOrderDetailTableAnnotationComposer,
    $$GmaoOrderDetailTableCreateCompanionBuilder,
    $$GmaoOrderDetailTableUpdateCompanionBuilder,
    (
      GmaoOrderDetailData,
      BaseReferences<_$AppDatabase, $GmaoOrderDetailTable, GmaoOrderDetailData>
    ),
    GmaoOrderDetailData,
    PrefetchHooks Function()> {
  $$GmaoOrderDetailTableTableManager(
      _$AppDatabase db, $GmaoOrderDetailTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GmaoOrderDetailTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GmaoOrderDetailTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GmaoOrderDetailTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> orderId = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<DateTime> downloadedAt = const Value.absent(),
          }) =>
              GmaoOrderDetailCompanion(
            orderId: orderId,
            payloadJson: payloadJson,
            downloadedAt: downloadedAt,
          ),
          createCompanionCallback: ({
            Value<int> orderId = const Value.absent(),
            required String payloadJson,
            required DateTime downloadedAt,
          }) =>
              GmaoOrderDetailCompanion.insert(
            orderId: orderId,
            payloadJson: payloadJson,
            downloadedAt: downloadedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$GmaoOrderDetailTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GmaoOrderDetailTable,
    GmaoOrderDetailData,
    $$GmaoOrderDetailTableFilterComposer,
    $$GmaoOrderDetailTableOrderingComposer,
    $$GmaoOrderDetailTableAnnotationComposer,
    $$GmaoOrderDetailTableCreateCompanionBuilder,
    $$GmaoOrderDetailTableUpdateCompanionBuilder,
    (
      GmaoOrderDetailData,
      BaseReferences<_$AppDatabase, $GmaoOrderDetailTable, GmaoOrderDetailData>
    ),
    GmaoOrderDetailData,
    PrefetchHooks Function()>;
typedef $$GmaoStatusTableCreateCompanionBuilder = GmaoStatusCompanion Function({
  Value<int> id,
  required String nameStatus,
  required DateTime cachedAt,
});
typedef $$GmaoStatusTableUpdateCompanionBuilder = GmaoStatusCompanion Function({
  Value<int> id,
  Value<String> nameStatus,
  Value<DateTime> cachedAt,
});

class $$GmaoStatusTableFilterComposer
    extends Composer<_$AppDatabase, $GmaoStatusTable> {
  $$GmaoStatusTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get nameStatus => $composableBuilder(
      column: $table.nameStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get cachedAt => $composableBuilder(
      column: $table.cachedAt, builder: (column) => ColumnFilters(column));
}

class $$GmaoStatusTableOrderingComposer
    extends Composer<_$AppDatabase, $GmaoStatusTable> {
  $$GmaoStatusTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get nameStatus => $composableBuilder(
      column: $table.nameStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get cachedAt => $composableBuilder(
      column: $table.cachedAt, builder: (column) => ColumnOrderings(column));
}

class $$GmaoStatusTableAnnotationComposer
    extends Composer<_$AppDatabase, $GmaoStatusTable> {
  $$GmaoStatusTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nameStatus => $composableBuilder(
      column: $table.nameStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get cachedAt =>
      $composableBuilder(column: $table.cachedAt, builder: (column) => column);
}

class $$GmaoStatusTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GmaoStatusTable,
    GmaoStatusData,
    $$GmaoStatusTableFilterComposer,
    $$GmaoStatusTableOrderingComposer,
    $$GmaoStatusTableAnnotationComposer,
    $$GmaoStatusTableCreateCompanionBuilder,
    $$GmaoStatusTableUpdateCompanionBuilder,
    (
      GmaoStatusData,
      BaseReferences<_$AppDatabase, $GmaoStatusTable, GmaoStatusData>
    ),
    GmaoStatusData,
    PrefetchHooks Function()> {
  $$GmaoStatusTableTableManager(_$AppDatabase db, $GmaoStatusTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GmaoStatusTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GmaoStatusTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GmaoStatusTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> nameStatus = const Value.absent(),
            Value<DateTime> cachedAt = const Value.absent(),
          }) =>
              GmaoStatusCompanion(
            id: id,
            nameStatus: nameStatus,
            cachedAt: cachedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String nameStatus,
            required DateTime cachedAt,
          }) =>
              GmaoStatusCompanion.insert(
            id: id,
            nameStatus: nameStatus,
            cachedAt: cachedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$GmaoStatusTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GmaoStatusTable,
    GmaoStatusData,
    $$GmaoStatusTableFilterComposer,
    $$GmaoStatusTableOrderingComposer,
    $$GmaoStatusTableAnnotationComposer,
    $$GmaoStatusTableCreateCompanionBuilder,
    $$GmaoStatusTableUpdateCompanionBuilder,
    (
      GmaoStatusData,
      BaseReferences<_$AppDatabase, $GmaoStatusTable, GmaoStatusData>
    ),
    GmaoStatusData,
    PrefetchHooks Function()>;
typedef $$GmaoPriorityTableCreateCompanionBuilder = GmaoPriorityCompanion
    Function({
  Value<int> id,
  required String namePriority,
  required DateTime cachedAt,
});
typedef $$GmaoPriorityTableUpdateCompanionBuilder = GmaoPriorityCompanion
    Function({
  Value<int> id,
  Value<String> namePriority,
  Value<DateTime> cachedAt,
});

class $$GmaoPriorityTableFilterComposer
    extends Composer<_$AppDatabase, $GmaoPriorityTable> {
  $$GmaoPriorityTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namePriority => $composableBuilder(
      column: $table.namePriority, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get cachedAt => $composableBuilder(
      column: $table.cachedAt, builder: (column) => ColumnFilters(column));
}

class $$GmaoPriorityTableOrderingComposer
    extends Composer<_$AppDatabase, $GmaoPriorityTable> {
  $$GmaoPriorityTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namePriority => $composableBuilder(
      column: $table.namePriority,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get cachedAt => $composableBuilder(
      column: $table.cachedAt, builder: (column) => ColumnOrderings(column));
}

class $$GmaoPriorityTableAnnotationComposer
    extends Composer<_$AppDatabase, $GmaoPriorityTable> {
  $$GmaoPriorityTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get namePriority => $composableBuilder(
      column: $table.namePriority, builder: (column) => column);

  GeneratedColumn<DateTime> get cachedAt =>
      $composableBuilder(column: $table.cachedAt, builder: (column) => column);
}

class $$GmaoPriorityTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GmaoPriorityTable,
    GmaoPriorityData,
    $$GmaoPriorityTableFilterComposer,
    $$GmaoPriorityTableOrderingComposer,
    $$GmaoPriorityTableAnnotationComposer,
    $$GmaoPriorityTableCreateCompanionBuilder,
    $$GmaoPriorityTableUpdateCompanionBuilder,
    (
      GmaoPriorityData,
      BaseReferences<_$AppDatabase, $GmaoPriorityTable, GmaoPriorityData>
    ),
    GmaoPriorityData,
    PrefetchHooks Function()> {
  $$GmaoPriorityTableTableManager(_$AppDatabase db, $GmaoPriorityTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GmaoPriorityTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GmaoPriorityTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GmaoPriorityTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> namePriority = const Value.absent(),
            Value<DateTime> cachedAt = const Value.absent(),
          }) =>
              GmaoPriorityCompanion(
            id: id,
            namePriority: namePriority,
            cachedAt: cachedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String namePriority,
            required DateTime cachedAt,
          }) =>
              GmaoPriorityCompanion.insert(
            id: id,
            namePriority: namePriority,
            cachedAt: cachedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$GmaoPriorityTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GmaoPriorityTable,
    GmaoPriorityData,
    $$GmaoPriorityTableFilterComposer,
    $$GmaoPriorityTableOrderingComposer,
    $$GmaoPriorityTableAnnotationComposer,
    $$GmaoPriorityTableCreateCompanionBuilder,
    $$GmaoPriorityTableUpdateCompanionBuilder,
    (
      GmaoPriorityData,
      BaseReferences<_$AppDatabase, $GmaoPriorityTable, GmaoPriorityData>
    ),
    GmaoPriorityData,
    PrefetchHooks Function()>;
typedef $$SyncQueueTableCreateCompanionBuilder = SyncQueueCompanion Function({
  Value<int> id,
  required int orderId,
  required String action,
  required String method,
  required String urlPath,
  required String bodyJson,
  required DateTime createdAt,
  Value<DateTime?> syncedAt,
  Value<String?> errorMessage,
  Value<int> retryCount,
});
typedef $$SyncQueueTableUpdateCompanionBuilder = SyncQueueCompanion Function({
  Value<int> id,
  Value<int> orderId,
  Value<String> action,
  Value<String> method,
  Value<String> urlPath,
  Value<String> bodyJson,
  Value<DateTime> createdAt,
  Value<DateTime?> syncedAt,
  Value<String?> errorMessage,
  Value<int> retryCount,
});

class $$SyncQueueTableFilterComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get orderId => $composableBuilder(
      column: $table.orderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get action => $composableBuilder(
      column: $table.action, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get method => $composableBuilder(
      column: $table.method, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get urlPath => $composableBuilder(
      column: $table.urlPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get bodyJson => $composableBuilder(
      column: $table.bodyJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnFilters(column));
}

class $$SyncQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get orderId => $composableBuilder(
      column: $table.orderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get action => $composableBuilder(
      column: $table.action, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get method => $composableBuilder(
      column: $table.method, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get urlPath => $composableBuilder(
      column: $table.urlPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get bodyJson => $composableBuilder(
      column: $table.bodyJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnOrderings(column));
}

class $$SyncQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get orderId =>
      $composableBuilder(column: $table.orderId, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => column);

  GeneratedColumn<String> get urlPath =>
      $composableBuilder(column: $table.urlPath, builder: (column) => column);

  GeneratedColumn<String> get bodyJson =>
      $composableBuilder(column: $table.bodyJson, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => column);
}

class $$SyncQueueTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()> {
  $$SyncQueueTableTableManager(_$AppDatabase db, $SyncQueueTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> orderId = const Value.absent(),
            Value<String> action = const Value.absent(),
            Value<String> method = const Value.absent(),
            Value<String> urlPath = const Value.absent(),
            Value<String> bodyJson = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime?> syncedAt = const Value.absent(),
            Value<String?> errorMessage = const Value.absent(),
            Value<int> retryCount = const Value.absent(),
          }) =>
              SyncQueueCompanion(
            id: id,
            orderId: orderId,
            action: action,
            method: method,
            urlPath: urlPath,
            bodyJson: bodyJson,
            createdAt: createdAt,
            syncedAt: syncedAt,
            errorMessage: errorMessage,
            retryCount: retryCount,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int orderId,
            required String action,
            required String method,
            required String urlPath,
            required String bodyJson,
            required DateTime createdAt,
            Value<DateTime?> syncedAt = const Value.absent(),
            Value<String?> errorMessage = const Value.absent(),
            Value<int> retryCount = const Value.absent(),
          }) =>
              SyncQueueCompanion.insert(
            id: id,
            orderId: orderId,
            action: action,
            method: method,
            urlPath: urlPath,
            bodyJson: bodyJson,
            createdAt: createdAt,
            syncedAt: syncedAt,
            errorMessage: errorMessage,
            retryCount: retryCount,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncQueueTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()>;
typedef $$TelemetryEventsTableCreateCompanionBuilder = TelemetryEventsCompanion
    Function({
  Value<int> id,
  Value<String?> eventId,
  required String eventType,
  Value<String?> sessionId,
  Value<int?> userId,
  required String tenant,
  required String payloadJson,
  required DateTime occurredAt,
});
typedef $$TelemetryEventsTableUpdateCompanionBuilder = TelemetryEventsCompanion
    Function({
  Value<int> id,
  Value<String?> eventId,
  Value<String> eventType,
  Value<String?> sessionId,
  Value<int?> userId,
  Value<String> tenant,
  Value<String> payloadJson,
  Value<DateTime> occurredAt,
});

class $$TelemetryEventsTableFilterComposer
    extends Composer<_$AppDatabase, $TelemetryEventsTable> {
  $$TelemetryEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get eventId => $composableBuilder(
      column: $table.eventId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get eventType => $composableBuilder(
      column: $table.eventType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tenant => $composableBuilder(
      column: $table.tenant, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
      column: $table.occurredAt, builder: (column) => ColumnFilters(column));
}

class $$TelemetryEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $TelemetryEventsTable> {
  $$TelemetryEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get eventId => $composableBuilder(
      column: $table.eventId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get eventType => $composableBuilder(
      column: $table.eventType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tenant => $composableBuilder(
      column: $table.tenant, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
      column: $table.occurredAt, builder: (column) => ColumnOrderings(column));
}

class $$TelemetryEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TelemetryEventsTable> {
  $$TelemetryEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<int> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get tenant =>
      $composableBuilder(column: $table.tenant, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => column);

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
      column: $table.occurredAt, builder: (column) => column);
}

class $$TelemetryEventsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TelemetryEventsTable,
    TelemetryEvent,
    $$TelemetryEventsTableFilterComposer,
    $$TelemetryEventsTableOrderingComposer,
    $$TelemetryEventsTableAnnotationComposer,
    $$TelemetryEventsTableCreateCompanionBuilder,
    $$TelemetryEventsTableUpdateCompanionBuilder,
    (
      TelemetryEvent,
      BaseReferences<_$AppDatabase, $TelemetryEventsTable, TelemetryEvent>
    ),
    TelemetryEvent,
    PrefetchHooks Function()> {
  $$TelemetryEventsTableTableManager(
      _$AppDatabase db, $TelemetryEventsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TelemetryEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TelemetryEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TelemetryEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String?> eventId = const Value.absent(),
            Value<String> eventType = const Value.absent(),
            Value<String?> sessionId = const Value.absent(),
            Value<int?> userId = const Value.absent(),
            Value<String> tenant = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<DateTime> occurredAt = const Value.absent(),
          }) =>
              TelemetryEventsCompanion(
            id: id,
            eventId: eventId,
            eventType: eventType,
            sessionId: sessionId,
            userId: userId,
            tenant: tenant,
            payloadJson: payloadJson,
            occurredAt: occurredAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String?> eventId = const Value.absent(),
            required String eventType,
            Value<String?> sessionId = const Value.absent(),
            Value<int?> userId = const Value.absent(),
            required String tenant,
            required String payloadJson,
            required DateTime occurredAt,
          }) =>
              TelemetryEventsCompanion.insert(
            id: id,
            eventId: eventId,
            eventType: eventType,
            sessionId: sessionId,
            userId: userId,
            tenant: tenant,
            payloadJson: payloadJson,
            occurredAt: occurredAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$TelemetryEventsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TelemetryEventsTable,
    TelemetryEvent,
    $$TelemetryEventsTableFilterComposer,
    $$TelemetryEventsTableOrderingComposer,
    $$TelemetryEventsTableAnnotationComposer,
    $$TelemetryEventsTableCreateCompanionBuilder,
    $$TelemetryEventsTableUpdateCompanionBuilder,
    (
      TelemetryEvent,
      BaseReferences<_$AppDatabase, $TelemetryEventsTable, TelemetryEvent>
    ),
    TelemetryEvent,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$GmaoOrdersListTableTableManager get gmaoOrdersList =>
      $$GmaoOrdersListTableTableManager(_db, _db.gmaoOrdersList);
  $$GmaoOrderDetailTableTableManager get gmaoOrderDetail =>
      $$GmaoOrderDetailTableTableManager(_db, _db.gmaoOrderDetail);
  $$GmaoStatusTableTableManager get gmaoStatus =>
      $$GmaoStatusTableTableManager(_db, _db.gmaoStatus);
  $$GmaoPriorityTableTableManager get gmaoPriority =>
      $$GmaoPriorityTableTableManager(_db, _db.gmaoPriority);
  $$SyncQueueTableTableManager get syncQueue =>
      $$SyncQueueTableTableManager(_db, _db.syncQueue);
  $$TelemetryEventsTableTableManager get telemetryEvents =>
      $$TelemetryEventsTableTableManager(_db, _db.telemetryEvents);
}
