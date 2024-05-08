import 'package:flutter/material.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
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
    // ignore: use_build_context_synchronously
    final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
    if (user.tokenUser != '') {
      if (mounted) context.go('/auth/dashboard/1');
    } else {
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    Color surface = Theme.of(context).colorScheme.surface;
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
