import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_application_1/config/app_navigator.dart';
import 'package:flutter_application_1/database/app_database.dart';
import 'package:flutter_application_1/firebase_options.dart';
import 'package:flutter_application_1/pages/intro_app.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/provider/history_provider.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/provider/select_servider.dart';
import 'package:flutter_application_1/provider/notification_provider.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';
import 'package:flutter_application_1/provider/theme_provider.dart';
import 'package:flutter_application_1/repository/gmao_offline_repository.dart';
import 'package:flutter_application_1/services/firebase_notifications.dart';
import 'package:flutter_application_1/services/telemetry/telemetry_navigator_observer.dart';
import 'package:flutter_application_1/services/telemetry/telemetry_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
  final db = AppDatabase();
  // La trazabilidad nunca debe bloquear el arranque de la app.
  await TelemetryService.instance
      .init(db)
      .timeout(const Duration(seconds: 5))
      .catchError((_) {});
  runApp(MyApp(db: db));
}

final _telemetryObserver = TelemetryNavigatorObserver();

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.db});
  final AppDatabase db;
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
            create: (context) => ThemeProvider(
                ThemeData(fontFamily: 'DM Sans', colorScheme: colorsDefaults))),
        ChangeNotifierProvider(create: (context) => SelectProvider()),
        ChangeNotifierProvider(create: (context) => HistoryLogProvider()),
        ChangeNotifierProvider(
            create: (context) => MesDataTableToolsProvider()),
        ChangeNotifierProvider(create: (context) => TenantClientProvider()),
        ChangeNotifierProvider(
            create: (context) => SharedPreferencesProvider()),
        ChangeNotifierProvider(create: (context) => NotificationProvider()),
        ChangeNotifierProvider(create: (context) => ConnectivityProvider()),
        Provider<AppDatabase>.value(value: db),
        ProxyProvider2<ConnectivityProvider, AppDatabase,
            GmaoOfflineRepository>(
          update: (context, connectivity, db, previous) =>
              GmaoOfflineRepository(db: db, connectivity: connectivity),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, child) => MaterialApp(
          navigatorKey: navigatorKey,
          navigatorObservers: [_telemetryObserver],
          initialRoute: '/',
          debugShowCheckedModeBanner: false,
          routes: {
            '/': (context) => const IntroApp(),
          },
          theme: theme.themeData,
          // Español por defecto: traduce los widgets Material (p. ej. el
          // calendario de showDatePicker) y hace que la semana empiece en lunes.
          locale: const Locale('es', 'ES'),
          supportedLocales: const [
            Locale('es', 'ES'),
            Locale('en', 'US'),
            Locale('ca', 'ES'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
  }
}
