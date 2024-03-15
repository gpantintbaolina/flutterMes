import 'package:flutter/material.dart';
import 'package:flutter_application_1/services/dio.dart';

class PdfDio extends HttpDioCustom {
  PdfDio({required BuildContext context}) : super(context: context);

  Future amount(form) async {
    return await dio.post('/pdf/amount', data: form);
  }
}
