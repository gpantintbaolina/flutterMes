import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/colors_compoents.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
// final dioDio  = await SharedPreferences.getInstance();
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // ChangeNotifierProvider(create: (context) => DioProvider()),
        ChangeNotifierProvider(
            create: (context) => SharedPreferencesProvider()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        title: 'Material App',
        theme: ThemeData(colorScheme: colorsDefaults),
        // theme: ThemeData(fontFamily: 'DM Sans', colorScheme: colorsDefaults),
      ),
    );
  }
}
