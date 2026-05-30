import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_application_1/config/app_navigator.dart';
import 'package:flutter_application_1/interfaces_frontend/app_notification.dart';
import 'package:flutter_application_1/services/httpClient.dart';
// ignore: library_prefixes
import 'package:socket_io_client/socket_io_client.dart' as IO;

enum NotificationBadgeState { off, on, notify }

class SystemNotificationEvent {
  final String type;
  final String title;
  final String body;
  const SystemNotificationEvent({
    required this.type,
    required this.title,
    required this.body,
  });
}

class NotificationProvider extends ChangeNotifier {
  List<AppNotification> _notifications = [];
  int _unreadCount = 0;
  NotificationBadgeState _badgeState = NotificationBadgeState.off;
  int _currentPage = 1;
  int _lastPage = 1;
  bool _loading = false;
  SystemNotificationEvent? _pendingSystemEvent;

  int _userId = -1;
  bool _pendingReload = false;

  IO.Socket? _socket;
  Timer? _notifyTimer;

  List<AppNotification> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  NotificationBadgeState get badgeState => _badgeState;
  bool get hasMore => _currentPage < _lastPage;
  bool get loading => _loading;
  SystemNotificationEvent? get pendingSystemEvent => _pendingSystemEvent;
  bool get pendingReload => _pendingReload;

  void clearPendingReload() {
    _pendingReload = false;
  }

  void connect({
    required int userId,
    required String room,
    required String socketBaseUrl,
  }) {
    if (_userId == userId && (_socket?.connected ?? false)) return;
    _userId = userId;
    _connectSocket(socketBaseUrl, room, userId);
    _loadUnreadSilent();
  }

  void _connectSocket(String socketBaseUrl, String room, int userId) {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = IO.io(
      socketBaseUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .setPath('/elastic/')
          .disableAutoConnect()
          .build(),
    );
    _socket!.connect();
    _socket!.onConnect((_) {
      debugPrint('[socket] connected -> join_room room=$room userId=$userId');
      _socket!.emit('join_room', {'room': room, 'userId': userId});
    });
    _socket!.onConnectError((e) => debugPrint('[socket] connect_error: $e'));
    _socket!.onError((e) => debugPrint('[socket] error: $e'));
    _socket!.onDisconnect((_) => debugPrint('[socket] disconnected'));
    _socket!.onAny((event, data) => debugPrint('[socket] ANY event=$event data=$data'));
    _socket!.on('update_records', (msg) {
      debugPrint('[socket] update_records: $msg');
      final params = msg is Map ? msg['params'] : null;
      if (params != null && params['reload'] == true) {
        _pendingReload = true;
        notifyListeners();
        _loadUnreadSilent();
      }
    });
    _socket!.on('notification_system', (data) {
      final params = data is Map ? data['params'] : null;
      if (params != null) {
        _pendingSystemEvent = SystemNotificationEvent(
          type: (params['type'] ?? 'success') as String,
          title: (params['title'] ?? '') as String,
          body: (params['body'] ?? '') as String,
        );
        notifyListeners();
      }
    });
  }

  void clearSystemEvent() {
    _pendingSystemEvent = null;
  }

  Future<void> refreshBadge() => _loadUnreadSilent();

  Map<String, dynamic> _toMap(dynamic result) {
    if (result is Map) return Map<String, dynamic>.from(result);
    return {};
  }

  Future<void> _loadUnreadSilent() async {
    if (_userId == -1) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    try {
      final result = await GetHttpClientCustom().getUrl(
        context: ctx,
        urlPath:
            'api/v1/notifications/user/$_userId/records?isRead=0&paginate=10&page=1&notUid=',
        loader: false,
        mounted: true,
      );
      final parsed = _toMap(result);
      final paginationNode = _toMap(parsed['data']);
      final newCount = (paginationNode['total'] as num? ?? 0).toInt();
      final prev = _unreadCount;
      _unreadCount = newCount;
      if (newCount > 0 && newCount > prev) {
        _setBadgeState(NotificationBadgeState.notify);
      } else if (newCount > 0) {
        _setBadgeState(NotificationBadgeState.on);
      } else {
        _setBadgeState(NotificationBadgeState.off);
      }
      notifyListeners();
    } catch (_) {}
  }

  void _setBadgeState(NotificationBadgeState state) {
    _badgeState = state;
    if (state == NotificationBadgeState.notify) {
      _notifyTimer?.cancel();
      _notifyTimer = Timer(const Duration(milliseconds: 3200), () {
        _badgeState = _unreadCount > 0
            ? NotificationBadgeState.on
            : NotificationBadgeState.off;
        notifyListeners();
      });
    }
  }

  Future<void> loadNotifications({bool loadMore = false}) async {
    if (_loading || _userId == -1) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    _loading = true;
    notifyListeners();
    try {
      final page = loadMore ? _currentPage + 1 : 1;
      final result = await GetHttpClientCustom().getUrl(
        context: ctx,
        urlPath:
            'api/v1/notifications/user/$_userId/records?paginate=10&page=$page&notUid=&progress=false&isRead=0&down_at=true',
        loader: false,
        mounted: true,
      );
      final parsed = _toMap(result);
      final rawList = (parsed['data']['data'] as List?) ?? [];
      final newNotifs = rawList
          .map((e) =>
              AppNotification.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (loadMore) {
        _notifications = [..._notifications, ...newNotifs];
      } else {
        _notifications = newNotifs;
      }
      final paginationNode = _toMap(parsed['data']);
      _currentPage = (paginationNode['current_page'] as num? ?? 1).toInt();
      _lastPage = (paginationNode['last_page'] as num? ?? 1).toInt();
    } catch (_) {
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<AppNotification?> getDetail(int notifId) async {
    if (_userId == -1) return null;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return null;
    try {
      final result = await GetHttpClientCustom().getUrl(
        context: ctx,
        urlPath:
            'api/v1/notifications/user/$_userId/records/$notifId?notUid=&progress=false&isRead=0&down_at=true',
        loader: false,
        mounted: true,
      );
      final parsed = _toMap(result);
      final detail = parsed['data'] ?? parsed;
      if (detail is Map) {
        final notif =
            AppNotification.fromJson(Map<String, dynamic>.from(detail));
        final idx = _notifications.indexWhere((n) => n.id == notifId);
        if (idx != -1 && notif.isRead && !_notifications[idx].isRead) {
          _notifications[idx] = notif;
          if (_unreadCount > 0) _unreadCount--;
          _badgeState = _unreadCount > 0
              ? NotificationBadgeState.on
              : NotificationBadgeState.off;
          notifyListeners();
        }
        return notif;
      }
    } catch (_) {}
    return null;
  }

  Future<void> markAllRead() async {
    if (_userId == -1) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    try {
      await GetHttpClientCustom().patchUrlDio(
        context: ctx,
        urlPath: 'api/v1/notifications/user/$_userId/reads/status',
        loader: false,
        jsonData: {'isRead': true},
      );
      _unreadCount = 0;
      _badgeState = NotificationBadgeState.off;
      _notifications =
          _notifications.map((n) => n.copyWith(isRead: true)).toList();
      notifyListeners();
    } catch (_) {}
  }

  void disconnect() {
    _notifyTimer?.cancel();
    _socket?.off('update_records');
    _socket?.off('notification_system');
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}
