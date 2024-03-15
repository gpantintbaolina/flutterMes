import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/user_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesProvider extends ChangeNotifier {
  UserProfile user = UserProfile(id: 1, token: '');
  get tokenUser => user.token;

  init() async {
    final pref = await SharedPreferences.getInstance();
    final currentToken = pref.getString('tokenUser');
    user.token = currentToken ?? '';
    notifyListeners();
  }
}
