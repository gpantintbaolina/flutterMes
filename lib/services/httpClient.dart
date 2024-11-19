import 'dart:convert';
import 'dart:io';
// import 'dart:typed_data';
import 'package:curl_logger_dio_interceptor/curl_logger_dio_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/loader.dart';
import 'package:flutter_application_1/hooks/user.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

class GetHttpClientCustom {
  final HttpClient httpClient = HttpClient();
  final Dio dio = Dio();

  urlTokenDie(
      {required int resStatus,
      required BuildContext context,
      required Map map}) async {
    if (resStatus == 401) {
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
    dio.interceptors.add(CurlLoggerDioInterceptor(convertFormData: true));
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (options, handler) {
          return handler.resolve(Response(
              requestOptions: options.requestOptions,
              data: utf8.decode(options.data)));
        },
        onError: (options, handler) async {
          final int statusCode = options.response!.statusCode ?? 500;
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
      return a;
    } on DioException catch (e) {
      if (loader == true) {
        // ignore: use_build_context_synchronously
        closeDialog(context);
      }
      if (e.response!.statusCode != null &&
          e.response!.statusCode is int &&
          e.response!.statusCode == 401) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      }
      return e;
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
      print('e.response.statusCode == 401 ${e.response!.statusCode}');
      if (e.response!.statusCode != null &&
          e.response!.statusCode is int &&
          e.response!.statusCode == 401) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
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
      if (e.response!.statusCode != null &&
          e.response!.statusCode is int &&
          e.response!.statusCode == 401) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      }
      return e.message;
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
      if (e.response!.statusCode != null &&
          e.response!.statusCode is int &&
          e.response!.statusCode == 401) {
        // ignore: use_build_context_synchronously
        await urlDioDie(context: context, requestOptions: e.requestOptions);
      }
      return e;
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
    final reply = await response.transform(utf8.decoder).join();
    final Map map = jsonDecode(reply);

    if (response.statusCode == 200) {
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
        final Map map = jsonDecode(reply);
        await urlTokenDie(
            resStatus: response.statusCode, context: context, map: map);
      }
      // ignore: use_build_context_synchronously
    }
  }
}
