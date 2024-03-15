import 'package:flutter/material.dart';

class HistoryLogProvider extends ChangeNotifier {
  List<String> _history = [];

  get lastPush => _history.last;

  pushHistory(String notification) {
    print('notify $notification');
    _history = [
      ..._history,
      ...[notification]
    ];
    // notifyListeners();
  }

  void removeOve() {
    if (_history.isNotEmpty) _history.removeLast();
    notifyListeners();
  }
}
