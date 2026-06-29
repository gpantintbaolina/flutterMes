import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/network_constants.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';

class IntroApp extends StatefulWidget {
  const IntroApp({super.key});

  @override
  State<IntroApp> createState() => _IntroAppState();
}

class _IntroAppState extends State<IntroApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      validateUser(context);
    });
  }

  Future<void> validateUser(BuildContext context) async {
    await Provider.of<SharedPreferencesProvider>(context, listen: false).init();
    if (!mounted) return;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    if (tenant.isEmpty) {
      RoutesV2().logIn(context: context);
      return;
    }

    final isOnline =
        Provider.of<ConnectivityProvider>(context, listen: false).isOnline;
    if (!isOnline) {
      // Sin conexión: ir al dashboard para permitir uso offline
      RoutesV2().dashboardPage(context: context);
      return;
    }

    try {
      await GetHttpClientCustom()
          .getUrl(
            context: context,
            mounted: mounted,
            urlPath: 'api/v1/auths2/config/modules?auth_user=true',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
      if (!mounted) return;
      RoutesV2().dashboardPage(context: context);
    } catch (e) {
      // Cerrar loader si quedó abierto (getUrl no llega a closeDialog al fallar)
      if (mounted) {
        try {
          closeDialog(context);
        } catch (_) {}
      }
      if (!mounted) return;
      // Sesión expirada: el cliente HTTP ya limpió el stack y redirigió al
      // login. No empujar el dashboard encima (causaba el dashboard "pegado").
      if (e == 'Tu sesión ha expirado' || isHandlingSessionExpired) {
        RoutesV2().logIn(context: context);
        return;
      }
      ;
      // Otros errores (timeout, sin red): ir al dashboard para uso offline.
      RoutesV2().dashboardPage(context: context);
    }
  }

  @override
  Widget build(BuildContext context) {
    Color surface = Theme.of(context).colorScheme.secondary;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: [Theme.of(context).colorScheme.primary, surface],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter)),
        child: Center(
            // child: SvgPicture.asset(
            //   'images/logoBgPurple.svg',
            //   semanticsLabel: 'Acme Logo',
            //   width: 150,
            // ),
            ),
      ),
    );
  }
}
