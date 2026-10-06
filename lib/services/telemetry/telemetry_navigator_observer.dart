import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/services/telemetry/telemetry_service.dart';

/// Informa a [TelemetryService] de la pantalla visible en cada momento.
/// Solo cuenta rutas de página: diálogos y loaders (PopupRoute) se ignoran.
class TelemetryNavigatorObserver extends NavigatorObserver {
  void _visible(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    TelemetryService.instance.onScreenChanged(
        route.settings.name ?? 'unnamed:${route.runtimeType}');
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _visible(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _visible(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _visible(newRoute);
}
