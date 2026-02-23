import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Expone el estado de conectividad (online/offline) y escucha cambios.
class ConnectivityProvider extends ChangeNotifier {
  ConnectivityProvider() {
    _subscription = Connectivity().onConnectivityChanged.listen(_onChange);
    _init();
  }

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline = true;
  List<ConnectivityResult> _lastResult = [];

  bool get isOnline => _isOnline;

  /// Último resultado de conectividad (wifi, mobile, ethernet, none).
  List<ConnectivityResult> get lastResult => List.unmodifiable(_lastResult);

  Future<void> _init() async {
    final result = await Connectivity().checkConnectivity();
    _updateFromResult(result);
  }

  void _onChange(List<ConnectivityResult> result) {
    _updateFromResult(result);
  }

  void _updateFromResult(List<ConnectivityResult> result) {
    _lastResult = result;
    final wasOnline = _isOnline;
    _isOnline = result.any((r) =>
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.ethernet);
    if (wasOnline != _isOnline) {
      notifyListeners();
    }
  }

  /// Comprueba de nuevo el estado (útil tras reintentar conexión).
  Future<void> check() async {
    final result = await Connectivity().checkConnectivity();
    _updateFromResult(result);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
