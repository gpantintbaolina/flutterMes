import 'package:flutter/material.dart';
import 'package:flutter_application_1/provider/history_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

returnPage(BuildContext context) {
  final myHistory = Provider.of<HistoryLogProvider>(context, listen: false);
  myHistory.removeOve();
}

pushingHistory(BuildContext context, String? route) {
  final myHistory = Provider.of<HistoryLogProvider>(context, listen: false);
  myHistory.pushHistory(route ?? '/');
}

returnBack(BuildContext context) {
  final myHistory = Provider.of<HistoryLogProvider>(context, listen: false);
  myHistory.removeOve();
  context.go(myHistory.lastPush);
}
