// ignore: file_names
import 'package:flutter/material.dart';
import 'package:flutter_application_1/hooks/return_page.dart';
import 'package:go_router/go_router.dart';

Widget pageBuilder(BuildContext context, GoRouterState state, Widget widget) {
  pushingHistory(context, state.uri.path);
  return widget;
}
