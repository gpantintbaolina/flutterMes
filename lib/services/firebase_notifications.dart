import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/app_navigator.dart';
import 'package:flutter_application_1/firebase_options.dart';
import 'package:flutter_application_1/provider/notification_provider.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';

const _channelId = 'high_importance_channel';
const _channelName = 'Notificaciones importantes';

final _localNotifications = FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class NotificationService {
  static final _messaging = FirebaseMessaging.instance;

  static Future<void> initialize(BuildContext context) async {
    await _requestPermissions();
    await _setupLocalNotifications();
    _setupForegroundHandler();
    _setupBackgroundOpenedHandler();
    await _handleInitialMessage();
    await _registerToken(context);
    _messaging.onTokenRefresh.listen((_) async {
      final ctx = navigatorKey.currentContext;
      if (ctx != null) await _registerToken(ctx);
    });
  }

  static Future<void> _requestPermissions() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  static Future<void> _setupLocalNotifications() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _localNotifications.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      importance: Importance.high,
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  static void _setupForegroundHandler() {
    FirebaseMessaging.onMessage.listen((message) {
      debugPrint(
          '[fcm] onMessage notif=${message.notification?.title} data=${message.data}');
      final notification = message.notification;
      if (notification == null) return;
      _localNotifications.show(
        notification.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
      _refreshNotifications();
    });
  }

  static void _setupBackgroundOpenedHandler() {
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _refreshNotifications();
      _handleNavigation(message.data);
    });
  }

  static Future<void> _handleInitialMessage() async {
    final message = await _messaging.getInitialMessage();
    if (message != null) {
      _refreshNotifications();
      _handleNavigation(message.data);
    }
  }

  static void _refreshNotifications() {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    final provider =
        Provider.of<NotificationProvider>(ctx, listen: false);
    provider.refreshBadge();
    provider.loadNotifications();
  }

  static void _handleNavigation(Map<String, dynamic> data) {
    // TODO: navegar según data['route'] una vez definido el esquema del payload
  }

  static Future<void> _registerToken(BuildContext context) async {
    try {
      final token = await _messaging.getToken();
      if (token == null) return;
      print('FCM Token: $token');
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/auths2/users/token',
        jsonData: FormData.fromMap({'token': token}),
        loader: false,
      );
    } catch (_) {}
  }
}
