import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/routes.dart';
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

  validateUser(BuildContext context) async {
    await Provider.of<SharedPreferencesProvider>(context, listen: false).init();
    // ignore: use_build_context_synchronously
    try {
      final tenant =
          Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
      if (tenant.isEmpty) {
        RoutesV2().logIn(context: context);
      } else {
        if (mounted) {
          await GetHttpClientCustom().getUrl(
            // ignore: use_build_context_synchronously
            context: context,
            mounted: mounted,
            urlPath: 'api/v1/auths2/config/modules?auth_user=true',
            // loader: false,
          );
          // await GetHttpClientCustom()
          //     .getDio(context: context, urlPath: 'api/v1/auths2/instance');
        }
        // ignore: use_build_context_synchronously;, use_build_context_synchronously
        RoutesV2().dashboardPage(context: context);
      }
    } catch (e) {
      // ignore: use_build_context_synchronously
      RoutesV2().logIn(context: context);
      // validateUser(context);
    } finally {}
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
