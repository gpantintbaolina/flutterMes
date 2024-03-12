import 'package:flutter_application_1/components/scaffold_component.dart';
import 'package:flutter_application_1/pages/intro_app.dart';
import 'package:go_router/go_router.dart';

final router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const IntroApp(),
    ),
    GoRoute(
        path: '/auth',
        redirect: (context, state) {
          return '/auth/dashboard';
          // try {
          //   await validateUser(context, state);
          //   return null;
          // } catch (e) {
          //   return '/login';
          // }
        },
        routes: [
          GoRoute(
              path: 'dashboard',
              builder: (context, state) => const ScaffoldComponent()),
        ]),
  ],
);
