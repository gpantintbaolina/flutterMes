import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:curl_logger_dio_interceptor/curl_logger_dio_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/config/app_navigator.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/is_json.dart';
import 'package:flutter_application_1/hooks/loader.dart';
import 'package:flutter_application_1/pages/login_page.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/telemetry/telemetry_service.dart';

import 'package:provider/provider.dart';

/// Evita apilar múltiples LoginPage cuando varias peticiones devuelven 401
/// simultáneamente (p.ej. al cargar el dashboard). Se reinicia en
/// LoginPage.initState una vez que el usuario llega a la pantalla de login.
bool isHandlingSessionExpired = false;

/// Redirige al login limpiando TODO el stack de navegación. Centralizado y
/// con guard de reentrada para que N respuestas 401 concurrentes solo
/// disparen una redirección (sin apilar LoginPages ni dejar loaders colgados).
Future<void> redirectToLoginOnSessionExpired(BuildContext context) async {
  if (isHandlingSessionExpired) return;
  isHandlingSessionExpired = true;
  await TelemetryService.instance.endSession(reason: 'expired');
  await Provider.of<SharedPreferencesProvider>(context, listen: false).close();
  final nav = navigatorKey.currentState;
  if (nav == null) {
    // El navigator aún no está montado: liberar el guard para poder
    // reintentar más tarde y no dejar la app en negro/pegada.
    isHandlingSessionExpired = false;
    return;
  }
  // pushAndRemoveUntil limpia TODO el stack (incluido cualquier loader/diálogo
  // abierto) y deja LoginPage como única ruta. No usar closeDialog aquí: hace
  // pop a ciegas y puede sacar la página real dejando la pantalla en negro.
  nav.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginPage()),
    (route) => false,
  );
}

class GetHttpClientCustom {
  final HttpClient httpClient = HttpClient();
  final Dio dio = Dio();

  urlTokenDie(
      {required int resStatus,
      required BuildContext context,
      redirectToLoginInComponent = false,
      required Map map}) async {
    if (resStatus == 401 || resStatus == 302) {
      // ignore: use_build_context_synchronously
      if (redirectToLoginInComponent == true) {
      } else {
        await redirectToLoginOnSessionExpired(context);
      }
      throw 'Tu sesión ha expirado';
    } else {
      throw map['errors']?['description'] ??
          map['errors'] ??
          'Error Desconocido';
    }
  }

  urlDioDie(
      {required BuildContext context,
      required RequestOptions requestOptions}) async {
    await redirectToLoginOnSessionExpired(context);
    throw DioException(
        message: 'Tu sesión ha expirado', requestOptions: requestOptions);
  }

  void _setTelemetryHeaders(HttpClientRequest request) {
    TelemetryService.instance.requestHeaders
        .forEach((key, value) => request.headers.set(key, value));
  }

  // ignore: empty_constructor_bodies
  GetHttpClientCustom() {
    dio.options.responseType = ResponseType.bytes;
    // Solo en debug: el logger de curl es costoso en móvil
    if (kDebugMode) {
      dio.interceptors.add(CurlLoggerDioInterceptor(convertFormData: true));
    }
    dio.interceptors.add(
      InterceptorsWrapper(
        // Trazabilidad: identifica teléfono y sesión en cada petición. Se
        // añade aquí porque cada método reemplaza dio.options.headers.
        onRequest: (options, handler) {
          options.headers.addAll(TelemetryService.instance.requestHeaders);
          return handler.next(options);
        },
        onResponse: (options, handler) {
          return handler.resolve(Response(
              requestOptions: options.requestOptions,
              data: utf8.decode(options.data)));
        },
        onError: (options, handler) async {
          // options.response puede ser null en errores de red/redirect sin cuerpo
          final int statusCode = options.response?.statusCode ?? 0;
          if (statusCode == 0) {
            // Sin respuesta del servidor (timeout, SSL, redirect sin body, etc.)
            return handler.reject(
              DioException(
                  requestOptions: options.requestOptions,
                  response: options.response,
                  message: 'Sin conexión con el servidor. Verifica tu red.'),
            );
          }
          final errorBack = options.response?.data != null
              ? utf8.decode(options.response!.data)
              : '';
          if (statusCode >= 500) {
            return handler.reject(
              DioException(
                  requestOptions: options.requestOptions,
                  response: options.response,
                  message:
                      'Error desconocido. En caso de persistir contacte nuestro equipo de soporte'),
            );
          } else {
            return handler.reject(
              DioException(
                  requestOptions: options.requestOptions,
                  message: errorBack,
                  response: options.response),
            );
          }
        },
      ),
    );
  }

  getDio(
      {required BuildContext context, required urlPath, loader = true}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };
    if (loader == true) {
      showLoaderComponent(context);
    }
    try {
      final Response a = await dio.get(
        tenant + urlPath,
      );
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      return isJSON(a.data) ?? [];
    } on DioException catch (e) {
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      final int statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      }
      rethrow;
    }
  }

  /// Descarga un fichero binario (p. ej. un PDF). Usa un Dio aparte porque el
  /// interceptor de [dio] decodifica todas las respuestas como UTF-8, lo que
  /// corrompería el fichero. Los errores se devuelven como [DioException] con
  /// el cuerpo (JSON) en `message`.
  Future<Uint8List> getBytesDio({
    required BuildContext context,
    required String urlPath,
    Map<String, dynamic>? queryParameters,
    bool loader = true,
  }) async {
    final prefs = Provider.of<SharedPreferencesProvider>(context, listen: false);
    final client = Dio(BaseOptions(
      responseType: ResponseType.bytes,
      headers: {
        'authorization': 'Bearer ${prefs.tokenUser}',
        ...TelemetryService.instance.requestHeaders,
      },
    ));
    if (loader == true) showLoaderComponent(context);
    try {
      final Response<List<int>> a = await client.get<List<int>>(
        prefs.tenant + urlPath,
        queryParameters: queryParameters,
      );
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      return Uint8List.fromList(a.data ?? const []);
    } on DioException catch (e) {
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      final int statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      }
      final body = e.response?.data;
      throw DioException(
        requestOptions: e.requestOptions,
        response: e.response,
        message: body is List<int>
            ? utf8.decode(body, allowMalformed: true)
            : (statusCode == 0
                ? 'Sin conexión con el servidor. Verifica tu red.'
                : e.message),
      );
    }
  }

  /// Variante de [getDio] para endpoints que devuelven un documento (HTML)
  /// en vez de JSON: devuelve el cuerpo como String sin pasarlo por
  /// [isJSON] (que devolvería `null`/`[]` al no ser JSON válido).
  ///
  /// Los errores siguen llegando como JSON: el interceptor los convierte en
  /// `DioException` con el cuerpo en `message`, así que un 422 nunca se
  /// trata como documento.
  Future<String> getHtmlDio({
    required BuildContext context,
    required String urlPath,
    Map<String, dynamic>? queryParameters,
    bool loader = true,
  }) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };
    if (loader == true) {
      showLoaderComponent(context);
    }
    try {
      final Response a = await dio.get(
        tenant + urlPath,
        queryParameters: queryParameters,
      );
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      return a.data as String;
    } on DioException catch (e) {
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      final int statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      }
      rethrow;
    }
  }

  postDio(
      {required BuildContext context,
      required urlPath,
      loader = true,
      required jsonData}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.contentType = 'multipart/form-data';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };

    if (loader == true) {
      showLoaderComponent(context);
    }

    try {
      final Response a = await dio.post(tenant + urlPath, data: jsonData);
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      return a;
    } on DioException catch (e) {
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      final int statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
    }
  }

  /// Variante de [postDio] que no depende de `context`/`Provider.of`.
  /// Pensada para llamadas de "fire and forget" desde `dispose()` u otros
  /// lugares donde el widget ya puede estar desmontado y el árbol de
  /// elementos ya no es seguro de consultar (token/tenant deben venir
  /// precacheados). No muestra loader ni maneja 401 (no hay context para
  /// redirigir al login de forma segura).
  Future<Response?> postDioWithToken({
    required String token,
    required String tenant,
    required urlPath,
    required jsonData,
  }) async {
    dio.options.contentType = 'multipart/form-data';
    dio.options.headers = {
      'authorization': 'Bearer $token',
    };
    try {
      return await dio.post(tenant + urlPath, data: jsonData);
    } on DioException catch (e) {
      print('Error al persistir (sin contexto): $e');
      return null;
    }
  }

  putDio(
      {required BuildContext context,
      required urlPath,
      loader = true,
      required jsonData}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.contentType = 'multipart/form-data';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };

    if (loader == true) {
      showLoaderComponent(context);
    }
    try {
      final Response a = await dio.put(tenant + urlPath, data: jsonData);
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      return a;
    } on DioException catch (e) {
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      final int statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
    }
  }

  postJsonDio(
      {required BuildContext context,
      required urlPath,
      loader = true,
      required jsonData}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.contentType = 'application/json';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };

    if (loader == true) showLoaderComponent(context);
    try {
      final Response a = await dio.post(tenant + urlPath, data: jsonData);
      if (loader == true) closeDialog(context);
      return a;
    } on DioException catch (e) {
      if (loader == true) closeDialog(context);
      // e.response puede ser null en fallos de red/timeout (el interceptor
      // rechaza sin cuerpo). Usar acceso seguro para no lanzar un TypeError
      // que enmascare el DioException original.
      final int statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 401 || statusCode == 302) {
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
    }
  }

  putJsonDio(
      {required BuildContext context,
      required urlPath,
      loader = true,
      required jsonData}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.contentType = 'application/json';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };

    if (loader == true) showLoaderComponent(context);
    try {
      final Response a = await dio.put(tenant + urlPath, data: jsonData);
      if (loader == true) closeDialog(context);
      return a;
    } on DioException catch (e) {
      if (loader == true) closeDialog(context);
      final int statusCode = e.response!.statusCode ?? 500;
      if (statusCode == 401 || statusCode == 302) {
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
    }
  }

  patchUrlDio(
      {required BuildContext context,
      required urlPath,
      required jsonData,
      loader = true}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.contentType = 'application/json';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };

    if (loader == true) {
      showLoaderComponent(context);
    }
    try {
      final Response a = await dio.patch(tenant + urlPath, data: jsonData);
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      return a;
    } on DioException catch (e) {
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      final int statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
    }
  }

  deleteDio(
      {required BuildContext context,
      required urlPath,
      loader = true,
      jsonData}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .tokenUser;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

    dio.options.contentType = 'application/json';
    dio.options.headers = {
      'authorization': 'Bearer $tokenUser',
    };

    if (loader == true) showLoaderComponent(context);
    try {
      final Response a = await dio.delete(tenant + urlPath, data: jsonData);
      if (loader == true) closeDialog(context);
      return a;
    } on DioException catch (e) {
      if (loader == true) closeDialog(context);
      final int statusCode = e.response!.statusCode ?? 500;
      if (statusCode == 401 || statusCode == 302) {
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
    }
  }

  getUrl(
      {required BuildContext context,
      required urlPath,
      loader = true,
      redirectToLoginInComponent = true,
      required mounted}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    final Uri choiceTenant = tenant == ''
        ? Uri.parse('https://api.admin.$domainDefine$urlPath')
        : Uri.parse(tenant + urlPath);
    if (loader == true && mounted == true) {
      showLoaderComponent(context);
    }

    HttpClientRequest request = await httpClient.getUrl(choiceTenant);
    request.headers.set('content-type', 'application/json');
    request.headers.set('accept', '*/*');
    request.headers.set('authorization', 'Bearer $tokenUser');
    _setTelemetryHeaders(request);
    HttpClientResponse response = await request.close();

    if (loader == true && mounted == true) {
      // ignore: use_build_context_synchronously
      closeDialog(context);
    }

    if (response.statusCode == 200) {
      final reply = await response.transform(utf8.decoder).join();
      final Map map = jsonDecode(reply);
      return map;
    } else {
      // ignore: use_build_context_synchronously
      if (response.statusCode == 302 || response.statusCode == 401) {
        await urlTokenDie(resStatus: 401, context: context, map: {});
      } else {
        final reply = await response.transform(utf8.decoder).join();
        print(reply);
        final Map map = reply.toLowerCase().contains('<!doctype html>')
            ? {}
            : jsonDecode(reply);

        await urlTokenDie(
            resStatus: response.statusCode, context: context, map: map);
      }
    }
  }

  getUrlAdmin(
      {required BuildContext context,
      required urlPath,
      loader = true,
      required mounted}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    final Uri choiceTenant =
        Uri.parse('https://api.admin.app.getassets-e.com/$urlPath');
    if (loader == true && mounted == true) {
      showLoaderComponent(context);
    }

    HttpClientRequest request = await httpClient.getUrl(choiceTenant);
    request.headers.set('content-type', 'application/json');
    request.headers.set('accept', '*/*');
    request.headers.set('authorization', 'Bearer $tokenUser');
    _setTelemetryHeaders(request);
    HttpClientResponse response = await request.close();

    if (loader == true && mounted == true) {
      // ignore: use_build_context_synchronously
      closeDialog(context);
    }

    if (response.statusCode == 200) {
      final reply = await response.transform(utf8.decoder).join();
      final Map map = jsonDecode(reply);
      return map;
    } else {
      // ignore: use_build_context_synchronously
      if (response.statusCode == 302 || response.statusCode == 401) {
        await urlTokenDie(resStatus: 401, context: context, map: {});
      } else {
        final reply = await response.transform(utf8.decoder).join();
        print(reply);
        final Map map = reply.toLowerCase().contains('<!doctype html>')
            ? {}
            : jsonDecode(reply);
        await urlTokenDie(
            resStatus: response.statusCode, context: context, map: map);
      }
    }
  }

  postUrl(
      {required BuildContext context,
      required urlPath,
      required jsonData,
      loader = true}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
    // https: //demogmao.tenant.preprod-dynamic.getassets-e.com/api/v1/personal/staff/list
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    final Uri choiceTenant = tenant == ''
        ? Uri.parse('https://api.admin.$domainDefine$urlPath')
        : Uri.parse(tenant + urlPath);
    if (loader == true) {
      showLoaderComponent(context);
    }

    HttpClientRequest request = await httpClient.postUrl(choiceTenant);
    request.headers.set('content-type', 'application/json');
    request.headers.set('accept', '*/*');
    request.headers.set('authorization', 'Bearer $tokenUser');
    _setTelemetryHeaders(request);
    request.write(json.encode(jsonData));
    HttpClientResponse response = await request.close();
    if (loader == true) {
      // ignore: use_build_context_synchronously
      closeDialog(context);
    }
    final reply = await response.transform(utf8.decoder).join();
    final Map map = jsonDecode(reply);
    if (response.statusCode == 200 || response.statusCode == 201) {
      return map;
    } else {
      // ignore: use_build_context_synchronously
      if (response.statusCode == 302 || response.statusCode == 401) {
        await urlTokenDie(resStatus: 401, context: context, map: {});
      } else {
        final Map map = jsonDecode(reply);
        await urlTokenDie(
            resStatus: response.statusCode, context: context, map: map);
      }
    }
  }

  putUrl(
      {required BuildContext context,
      required urlPath,
      required jsonData,
      Stream<List<int>>? stream,
      loader = true}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
    // https: //demogmao.tenant.preprod-dynamic.getassets-e.com/api/v1/personal/staff/list
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    final Uri choiceTenant = tenant == ''
        ? Uri.parse('https://api.admin.$domainDefine$urlPath')
        : Uri.parse(tenant + urlPath);
    if (loader == true) {
      showLoaderComponent(context);
    }

    HttpClientRequest request = await httpClient.putUrl(choiceTenant);
    request.headers.set('content-type', 'application/json');
    request.headers.set('accept', '*/*');
    request.headers.set('authorization', 'Bearer $tokenUser');
    _setTelemetryHeaders(request);
    request.write(json.encode(jsonData));
    // request.addStream(stream!);
    HttpClientResponse response = await request.close();
    if (stream != null) {}
    if (loader == true) {
      // ignore: use_build_context_synchronously
      closeDialog(context);
    }
    final reply = await response.transform(utf8.decoder).join();
    if (response.statusCode == 200) {
      final Map? map = jsonDecode(reply);
      return map;
    } else {
      if (response.statusCode == 302 || response.statusCode == 401) {
        await urlTokenDie(resStatus: 401, context: context, map: {});
      } else {
        final map = jsonDecode(reply);
        await urlTokenDie(
            resStatus: response.statusCode,
            context: context,
            map: map is Map ? map : {});
      }
      // ignore: use_build_context_synchronously
    }
  }
}
