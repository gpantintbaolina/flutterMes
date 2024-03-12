import 'package:flutter/material.dart';
import 'package:flutter_application_1/services/dio.dart';

class UserDio extends HttpDioCustom {
  UserDio({required BuildContext context}) : super(context: context);

  Future authMe() async {
    return await dio.get('/auth/me');
  }
}
