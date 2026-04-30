/// Helper compartido por todos los widget tests.
///
/// Envuelve cualquier widget con el árbol de providers mínimo que necesita
/// la app para renderizar (mismo conjunto que `main.dart`), más un
/// [MaterialApp] que provee Navigator, Theme y MediaQuery.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_application_1/provider/theme_provider.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/provider/select_servider.dart';
import 'package:flutter_application_1/provider/history_provider.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';

/// Envuelve [child] con todos los providers de la app y un [MaterialApp].
///
/// Las llamadas HTTP realizadas dentro del widget fallarán en el entorno de
/// test (sin red real), pero todos los bloques catch las absorben, por lo que
/// el widget sigue renderizándose sin lanzar excepciones.
Widget providerWrapper(Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(
          ThemeData(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1453A4),
              onPrimary: Colors.white,
            ),
          ),
        ),
      ),
      ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
      ChangeNotifierProvider(create: (_) => SharedPreferencesProvider()),
      ChangeNotifierProvider(create: (_) => SelectProvider()),
      ChangeNotifierProvider(create: (_) => HistoryLogProvider()),
      ChangeNotifierProvider(create: (_) => MesDataTableToolsProvider()),
      ChangeNotifierProvider(create: (_) => TenantClientProvider()),
    ],
    child: MaterialApp(home: child),
  );
}
