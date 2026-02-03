import 'package:firebase_messaging/firebase_messaging.dart';

class NotificationFirebase {
  final _firebaseMessaging = FirebaseMessaging.instance;

  Future<void> handleBackgroundMessage(RemoteMessage message) async {
    //
  }

  Future<void> handleOnMessage(RemoteMessage message) async {
    //
  }

  Future<String?> initNotifications() async {
    await _firebaseMessaging.requestPermission();
    return await _firebaseMessaging.getToken();
    // ignore: use_build_context_synchronously
  }
}
