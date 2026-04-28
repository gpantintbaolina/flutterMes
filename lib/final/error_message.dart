import 'package:dio/dio.dart';
import 'package:flutter_application_1/hooks/is_json.dart';

errorMessage(DioException e) {
  final error = isJSON(e.message ?? '');
  return error != null
      ? error?['errors']?['description'] ?? 'Error desconocido'
      : e.message;
}

errorMessageLipasam(DioException e) {
  final error = isJSON(e.message ?? '');
  return error != null
      ? 'SAP_LIPASAM :${error?['errors']?['description']}'
      : e.message;
}
