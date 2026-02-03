import 'package:flutter/material.dart';
import 'package:flutter_application_1/provider/history_provider.dart';
import 'package:provider/provider.dart';

pushingHistory(BuildContext context, String? route) {
  final myHistory = Provider.of<HistoryLogProvider>(context, listen: false);
  myHistory.pushHistory(route ?? '/');
}

returnBack(BuildContext context) {
  Navigator.pop(context);
}
