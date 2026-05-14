import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:curl_logger_dio_interceptor/curl_logger_dio_interceptor.dart';

class SapLipasamService {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://presga.lipasam.es',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  )..interceptors.add(CurlLoggerDioInterceptor(convertFormData: true));

  /// Login endpoint to SAP Lipasam. Returns decoded JSON Map.
  Future<Map<String, dynamic>> login() async {
    final Response res = await _dio.post(
      '/login',
      data: const {
        'username': 'sga',
        'password': 'Sist@Alm2025',
      },
    );
    return _normalizeResponse(res);
  }

  /// Consultar pedidos endpoint.
  Future<Map<String, dynamic>> consultarPedidos({
    required String token,
    required String desde,
    required String hasta,
    required String numeroProveedor,
    required String numeroPedido,
  }) async {
    final Response res = await _dio.post(
      '/consultar_pedidos',
      data: {
        'token': token,
        'desde': desde,
        'hasta': hasta,
        'numero_proveedor': numeroProveedor,
        'numero_pedido': numeroPedido,
      },
    );
    return _normalizeResponse(res);
  }

  Future<Map<String, dynamic>> generarAlbaran({
    required String token,
    required String fechaDeDocumento,
    required String fechaDeContabilizacion,
    required String numeroPedido,
    required List posiciones,
    required String referenciaProveedor,
  }) async {
    final form = {
      "token": token,
      "fecha_documento": fechaDeDocumento,
      "fecha_contabilizacion": fechaDeContabilizacion,
      "pedido": numeroPedido,
      "posiciones": posiciones,
      "referencia_proveedor": referenciaProveedor,
    };
    final Response res = await _dio.post(
      '/generar_albaran',
      data: form,
    );
    return _normalizeResponse(res);
  }

  Map<String, dynamic> _normalizeResponse(Response res) {
    if (res.data is String) {
      try {
        return jsonDecode(res.data as String) as Map<String, dynamic>;
      } catch (_) {
        return {'raw': res.data};
      }
    }
    if (res.data is Map<String, dynamic>) {
      return res.data as Map<String, dynamic>;
    }
    return {};
  }
}
