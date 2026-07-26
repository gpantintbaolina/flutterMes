import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Cliente de los endpoints **proxy** SAP del backend propio (ver SPEC-069).
///
/// La app ya NO habla directo con SAP ni conoce sus credenciales/host: todo
/// pasa por el backend (`v1/sga3v/sap/*`), que autentica con el Bearer de la
/// plataforma y añade la tenancy por dominio (vía [GetHttpClientCustom]).
///
/// La mutación (generar albarán) NO vive aquí: se hace con el endpoint
/// transaccional `api/v1/sga/albaran/receptions/generate` desde la propia
/// página (`handleSubmitSap`).
class SapLipasamService {
  /// Login SAP a través del proxy del backend. Devuelve el contenido de
  /// `data` (que incluye `token`).
  Future<Map<String, dynamic>> login(BuildContext context) async {
    final Response res = await GetHttpClientCustom().postJsonDio(
      context: context,
      urlPath: 'api/v1/sga3v/sap/login',
      jsonData: const {},
      loader: false,
    );
    return _extractData(res);
  }

  /// Consulta de pedidos/posiciones a través del proxy del backend. El backend
  /// normaliza `posiciones` a lista plana. Devuelve el contenido de `data`
  /// (que incluye `posiciones`).
  Future<Map<String, dynamic>> consultarPedidos({
    required BuildContext context,
    required String token,
    required String desde,
    required String hasta,
    required String numeroProveedor,
    required String numeroPedido,
  }) async {
    final Response res = await GetHttpClientCustom().postJsonDio(
      context: context,
      urlPath: 'api/v1/sga3v/sap/consultar-pedidos',
      jsonData: {
        'token': token,
        'desde': desde,
        'hasta': hasta,
        'numero_proveedor': numeroProveedor,
        'numero_pedido': numeroPedido,
      },
      loader: false,
    );
    return _extractData(res);
  }

  /// Decodifica el body (el interceptor de [GetHttpClientCustom] entrega
  /// `res.data` como String utf8) y devuelve el objeto `data`.
  Map<String, dynamic> _extractData(Response res) {
    final dynamic decoded =
        res.data is String ? jsonDecode(res.data as String) : res.data;
    if (decoded is Map && decoded['data'] is Map) {
      return Map<String, dynamic>.from(decoded['data'] as Map);
    }
    if (decoded is Map<String, dynamic>) return decoded;
    return {};
  }
}
