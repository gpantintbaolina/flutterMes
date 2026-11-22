import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/dashboard_section.dart';
import 'package:flutter_application_1/interfaces_frontend/user_interface.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/telemetry/telemetry_service.dart';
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
        groups: userDecode['groups'] ?? [],
        staffId: int.tryParse('${userDecode['staff_id'] ?? ''}'));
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

  Future<List<DashboardSection>> getSections() async {
    final pref = await SharedPreferences.getInstance();
    final raw = pref.getString('dashboardSections');
    if (raw == null || raw.isEmpty) return [];
    final List decoded = jsonDecode(raw);
    return decoded
        .map((e) => DashboardSection.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveSections(List<DashboardSection> sections) async {
    final pref = await SharedPreferences.getInstance();
    await pref.setString('dashboardSections',
        jsonEncode(sections.map((s) => s.toJson()).toList()));
  }

  Future<void> syncMenuConfigToBackend(BuildContext context) async {
    try {
      final sections = await getSections();
      final moduleOrder = await getModuleOrder();
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/auths2/users/menu-config',
        jsonData: FormData.fromMap({
          'sections': jsonEncode(sections.map((s) => s.toJson()).toList()),
          'module_order': jsonEncode(moduleOrder),
        }),
        loader: false,
      );
    } catch (_) {
      // Silencioso: no bloquear la UI si falla el sync
    }
  }

  Future<void> loadMenuConfigFromBackend(BuildContext context) async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/auths2/users/menu-config',
        loader: false,
      );
      final data = res is Map ? res['data'] : null;
      if (data == null) return;

      if (data['sections'] is List) {
        final secs = (data['sections'] as List)
            .map((e) => DashboardSection.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await saveSections(secs);
      }
      if (data['module_order'] is List) {
        await saveModuleOrder(List<String>.from(data['module_order']));
      }
    } catch (_) {
      // Si falla el backend, usar config local existente
    }
  }

  close() async {
    // Cierra la sesión de trazabilidad antes de borrar el token (no-op si ya
    // se cerró, p. ej. por sesión expirada).
    await TelemetryService.instance.endSession();
    final pref = await SharedPreferences.getInstance();
    pref.remove('tokenUser');
    pref.remove('user');
    pref.remove('tenancy');
    pref.remove('dashboardSections');
    user = UserProfile(
        id: -1, username: '', email: '', permissions: [], groups: []);
    notifyListeners();
  }
}
