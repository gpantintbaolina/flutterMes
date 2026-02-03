import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:provider/provider.dart';

SharedPreferencesProvider currentUser({required BuildContext context}) {
  return Provider.of<SharedPreferencesProvider>(context, listen: false);
}

String returnLink({required BuildContext context, required String path}) {
  return '${currentUser(context: context).tenant}$path';
}
