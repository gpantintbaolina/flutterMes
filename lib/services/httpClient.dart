import 'dart:convert';
import 'dart:io';
// import 'dart:typed_data';
import 'package:curl_logger_dio_interceptor/curl_logger_dio_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/is_json.dart';
import 'package:flutter_application_1/hooks/loader.dart';
import 'package:flutter_application_1/hooks/user.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';

import 'package:provider/provider.dart';

class GetHttpClientCustom {
  final HttpClient httpClient = HttpClient();
  final Dio dio = Dio();

  urlTokenDie(
      {required int resStatus,
      required BuildContext context,
      required Map map}) async {
    if (resStatus == 401 || resStatus == 302) {
      // ignore: use_build_context_synchronously

      // Navigator.popUntil(context, (a) {
      //   return a.settings.name == 'introApp';
      // });
      await currentUser(context: context).close();
      RoutesV2().logIn(context: context);
      // Navigator.of(context).
      // Navigator.of(context).pushNamed('/login');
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
    await currentUser(context: context).close();
    RoutesV2().logIn(context: context);
    throw DioException(
        message: 'Tu sesión ha expirado', requestOptions: requestOptions);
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
        onResponse: (options, handler) {
          return handler.resolve(Response(
              requestOptions: options.requestOptions,
              data: utf8.decode(options.data)));
        },
        onError: (options, handler) async {
          final int statusCode = options.response!.statusCode ?? 500;
          final errorBack = utf8.decode(options.response?.data);
          print('Error back: $errorBack');
          if (statusCode >= 500) {
            return handler.reject(
              DioException(
                  requestOptions: options.requestOptions,
                  response: options.response,
                  message:
                      'Error desconocido. En caso de persistir contacte nuestro equipo de soporte'),
            );
          } else {
            final String ab = utf8.decode(options.response!.data);
            return handler.reject(
              DioException(
                  requestOptions: options.requestOptions,
                  message: ab,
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
      final int statusCode = e.response!.statusCode ?? 500;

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
      final int statusCode = e.response!.statusCode ?? 500;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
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
      final int statusCode = e.response!.statusCode ?? 500;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        print('${e.response!.data}');
        // ignore: use_rethrow_when_possible
        throw e;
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
      final int statusCode = e.response!.statusCode ?? 500;
      if (statusCode == 401 || statusCode == 302) {
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        throw e;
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
        throw e;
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
      final int statusCode = e.response!.statusCode ?? 500;
      if (statusCode == 401 || statusCode == 302) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      } else {
        rethrow;
      }
    }
  }

  deleteDio(
      {required BuildContext context, required urlPath, loader = true}) async {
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
      final Response a = await dio.delete(tenant + urlPath);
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
