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
    dio.options.baseUrl = 'https://apitasking.onrender.com';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };
  }
}
