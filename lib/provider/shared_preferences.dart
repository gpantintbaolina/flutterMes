import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/user_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesProvider extends ChangeNotifier {
  UserProfile user =
      UserProfile(id: -1, username: '', email: '', permissions: [], groups: []);
  String tenant = '';
  String tokenNew = '';
  String lang = 'es';

  get tokenUser => tokenNew;
  get currentTenant => tenant;
  get justTenant => tenant != '' ? tenant.split('.')[0].split('//')[1] : '';
  get currentLang => lang;

  updateTenant(String tenancy) async {
    final pref = await SharedPreferences.getInstance();
    pref.setString('tenancy', tenancy);
    tenant = tenancy;
    notifyListeners();
  }

  init() async {
    final pref = await SharedPreferences.getInstance();
    final currentToken = pref.getString('tokenUser');
    final user2 = pref.getString('user');
    final tenancy = pref.getString('tenancy');
    final userDecode = jsonDecode(user2 ?? '{}');
    tokenNew = currentToken ?? '';
    tenant = tenancy ?? '';
    user = UserProfile(
        username: userDecode['username'] ?? '',
        id: userDecode['id'] ?? -1,
        email: userDecode['email'] ?? '',
        permissions: userDecode['permissions'] ?? [],
        groups: userDecode['groups'] ?? []);
    notifyListeners();
  }

  Future<List<String>> getModuleOrder() async {
    final pref = await SharedPreferences.getInstance();
    return pref.getStringList('moduleOrder') ?? [];
  }

  Future<void> saveModuleOrder(List<String> keys) async {
    final pref = await SharedPreferences.getInstance();
    await pref.setStringList('moduleOrder', keys);
  }

  close() async {
    final pref = await SharedPreferences.getInstance();
    pref.remove('tokenUser');
    pref.remove('user');
    pref.remove('tenancy');
    user = UserProfile(
        id: -1, username: '', email: '', permissions: [], groups: []);
    notifyListeners();
  }
}
