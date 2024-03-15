import 'package:flutter_application_1/components/scaffold_component.dart';
import 'package:flutter_application_1/final/page_builder.dart';
import 'package:flutter_application_1/pages/form_pdf_audio.dart';
import 'package:flutter_application_1/pages/intro_app.dart';
import 'package:go_router/go_router.dart';

final router = GoRouter(
  observers: [],
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) =>
          pageBuilder(context, state, const IntroApp()),
    ),
    GoRoute(
        path: '/form',
        redirect: (context, state) {
          return state.fullPath;
        },
        routes: [
          GoRoute(
              path: 'pdfAudio',
              builder: (context, state) =>
                  pageBuilder(context, state, const PdfAudioForm()))
        ]),
    GoRoute(
        path: '/auth',
        redirect: (context, state) {
          return state.uri.path;
          // try {
          //   await validateUser(context, state);
          //   return null;
          // } catch (e) {
          //   return '/login';
          // }
        },
        routes: [
          GoRoute(
              path: 'dashboard/:id',
              builder: (context, state) {
                print(state.pathParameters);
                final int id = int.parse(state.pathParameters['id'] ?? '0');
                print(id);
                return pageBuilder(
                    context,
                    state,
                    ScaffoldComponent(
                      pageIndex: id,
                    ));
              }),
        ]),
  ],
);
