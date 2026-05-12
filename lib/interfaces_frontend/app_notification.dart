class AppNotification {
  final int id;
  final String title;
  final String? description;
  final String? messageHtml;
  final String? attachment;
  final DateTime createdAt;
  final bool isRead;
  final int? custom;
  final int? ordersTaskId;

  const AppNotification({
    required this.id,
    required this.title,
    this.description,
    this.messageHtml,
    this.attachment,
    required this.createdAt,
    required this.isRead,
    this.custom,
    this.ordersTaskId,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    // message puede ser {} (vacío) o {"message": "<p>html</p>"}
    String? extractHtml() {
      final msg = json['message'];
      if (msg is! Map || msg.isEmpty) return null;
      final inner = msg['message'];
      return (inner is String && inner.isNotEmpty) ? inner : null;
    }

    return AppNotification(
      id: (json['id'] as num).toInt(),
      title: (json['title'] ?? '').toString(),
      description: json['description'] as String?,
      messageHtml: extractHtml(),
      attachment: json['attachment'] as String?,
      createdAt: DateTime.tryParse(
              (json['created_at'] ?? '').toString()) ??
          DateTime.now(),
      isRead: (json['isRead'] as num? ?? 0).toInt() == 1,
      custom: (json['custom'] as num?)?.toInt(),
      ordersTaskId: (json['orders_task_id'] as num?)?.toInt(),
    );
  }

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        title: title,
        description: description,
        messageHtml: messageHtml,
        attachment: attachment,
        createdAt: createdAt,
        isRead: isRead ?? this.isRead,
        custom: custom,
        ordersTaskId: ordersTaskId,
      );
}
