import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:provider/provider.dart';

abstract class HttpDioCustom {
  final dio = Dio();

  HttpDioCustom({required BuildContext context}) {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    dio.options.baseUrl = 'https://copynow.zapto.org';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (options, handler) {
          return handler.resolve(
            Response(
                requestOptions: options.requestOptions,
                data: options.data[0]['data']),
          );
        },
        onError: (options, handler) {
          return handler.reject(
            DioException(
                requestOptions: options.requestOptions,
                message:
                    'Error desconocido. Si el problema persiste, pongase en contacto con nuestro equipo de soporte.'),
          );
        },
      ),
    );
  }
}
