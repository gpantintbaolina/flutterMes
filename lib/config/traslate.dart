import 'package:flutter/material.dart';
import 'package:flutter_application_1/lang/cat.dart';
import 'package:flutter_application_1/lang/en.dart';
import 'package:flutter_application_1/lang/es.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:provider/provider.dart';

String traslate({required BuildContext context, required String code}) {
  final String lang =
      Provider.of<SharedPreferencesProvider>(context, listen: false).lang;
  // final String lang = pref.getString('lang') ?? 'es';
  switch (lang) {
    case 'es':
      return es[code] ?? code;
    case 'en':
      return en[code] ?? code;
    case 'cat':
      return cat[code] ?? code;
    default:
      return es[code] ?? code;
  }
}
