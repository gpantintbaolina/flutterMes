import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/colors_compoents.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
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
    if (mounted) context.go('/auth/dashboard/1');
    // if (mounted) {
    //   final Response res = await UserDio(context: context).authMe();
    //   print('REEES ${res}');
    // }
    // ;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
          Theme.of(context).colorScheme.primary,
          colorsDefaults.surface
        ], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
        child: Center(
          child: SvgPicture.asset(
            'images/logoBgPurple.svg',
            semanticsLabel: 'Acme Logo',
            width: 150,
          ),
        ),
      ),
    );
  }
}
