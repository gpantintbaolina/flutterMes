import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/loader_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;

class GetHttpClientCustom {
  final HttpClient httpClient = HttpClient();
  final Dio dio = Dio();
  final httpCustom = http.MultipartRequest;

  // postImage(
  //     {required BuildContext context,
  //     required urlPath,
  //     required formData}) async {
  //   final tokenUser =
  //       Provider.of<SharedPreferencesProvider>(context, listen: false)
  //           .tokenUser;
  //   final tenant =
  //       Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;

  //   // dio.options.baseUrl = tenant;
  //   dio.options.headers = {
  //     'authorization': 'Bearer $tokenUser',
  //   };

  //   // return DioClient
  //   dio.interceptors.add(
  //     InterceptorsWrapper(
  //       // onResponse: (options, handler) {
  //       //   return handler.resolve(
  //       //     Response(
  //       //         requestOptions: options.requestOptions,
  //       //         data: options.data['data']),
  //       //   );
  //       // },
  //       onError: (options, handler) {
  //         return handler.reject(
  //           DioException(
  //               requestOptions: options.requestOptions,
  //               message:
  //                   'Error desconocido. Si el problema persiste, pongase en contacto con nuestro equipo de soporte.'),
  //         );
  //       },
  //     ),
  //   );

  //   final Response a =
  //       await dio.postUri(Uri.parse(tenant + urlPath), data: formData);
  //   // final ab = a.statusCode;
  //   // print(ab);
  // }

  // Future upImage(
  //     {required File imageFile,
  //     required BuildContext context,
  //     required urlPath,
  //     required method,
  //     required key,
  //     Map<String, dynamic>? jsonData,
  //     loader = true}) async {
  //   final tokenUser =
  //       Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
  //   final tenant =
  //       Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
  //   if (loader == true) {
  //     showDialog(
  //       barrierDismissible: false,
  //       context: context,
  //       builder: (context) {
  //         return const AlertDialog(
  //           backgroundColor: Colors.transparent,
  //           shadowColor: Colors.transparent,
  //           content: SizedBox(
  //               height: 50,
  //               width: 50,
  //               child: Column(
  //                 mainAxisAlignment: MainAxisAlignment.center,
  //                 children: [
  //                   LoaderComponent(),
  //                 ],
  //               )),
  //         );
  //       },
  //     );
  //   }
  //   // Obtiene la longitvar rchivo
  //   var length = await imageFile.length();
  //   // URL del servidor
  //   var uri = Uri.parse(tenant + urlPath);
  //   print(uri);
  //   // Crea una solicitud multipartes
  //   var request = http.MultipartRequest(method, uri);
  //   // Agrega el archivo al formulario multipartes
  //   var multipartFile = http.MultipartFile(key, imageFile.openRead(), length,
  //       filename: imageFile.path);
  //   request.files.add(multipartFile);
  //   // Agrega encabezados (por ejemplo, token de autorización)
  //   // request.headers['content-type'] = 'multipart/form-data';
  //   request.fields['abcd'] = 'qlq';
  //   request.headers['authorization'] = 'Bearer $tokenUser';
  //   if (jsonData != null) {
  //     final keys = jsonData.keys;
  //     for (var element in keys) {
  //       request.fields[element] = jsonEncode(jsonData[element]);
  //     }
  //   }

  //   // Envía la solicitud
  //   final http.StreamedResponse response = await request.send();
  //   final String st = await response.stream.bytesToString();
  //   // Maneja la respuesta (por ejemplo, verifica el estado)
  //   print('RES ${request.fields}');
  //   print('RESPOMSE ${st}');
  //   if (response.statusCode == 200) {
  //     // Éxito
  //     return response;
  //     // print('Imagen enviada correctamente');
  //   } else {
  //     // Error
  //     // print('Error al enviar la imagen: ${response.reasonPhrase}');
  //     throw response.reasonPhrase ?? 'Error Desconocido';
  //   }
  // }

  getUrl(
      {required BuildContext context, required urlPath, loader = true}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    final Uri choiceTenant = tenant == ''
        ? Uri.parse('https://api.admin.$domainDefine$urlPath')
        : Uri.parse(tenant + urlPath);
    print(choiceTenant);
    if (loader == true) {
      showDialog(
        barrierDismissible: false,
        context: context,
        builder: (context) {
          return const AlertDialog(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            content: SizedBox(
                height: 50,
                width: 50,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    LoaderComponent(),
                  ],
                )),
          );
        },
      );
    }

    HttpClientRequest request = await httpClient.getUrl(choiceTenant);
    request.headers.set('content-type', 'application/json');
    request.headers.set('accept', '*/*');
    request.headers.set('authorization', 'Bearer $tokenUser');
    HttpClientResponse response = await request.close();
    if (loader == true) {
      // ignore: use_build_context_synchronously
      closeDialog(context);
    }
    final reply = await response.transform(utf8.decoder).join();
    // print('$domainDefine, $urlPath $reply');
    final Map map = jsonDecode(reply);

    if (response.statusCode == 200) {
      return map;
    } else {
      throw map?['errors'] ?? 'Error Desconocido';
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
      showDialog(
        barrierDismissible: false,
        context: context,
        builder: (context) {
          return const AlertDialog(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            content: SizedBox(
                height: 50,
                width: 50,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    LoaderComponent(),
                  ],
                )),
          );
        },
      );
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
      throw map?['errors']?['description'] ??
          map?['errors'] ??
          'Error Desconocido';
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
      showDialog(
        barrierDismissible: false,
        context: context,
        builder: (context) {
          return const AlertDialog(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            content: SizedBox(
                height: 50,
                width: 50,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    LoaderComponent(),
                  ],
                )),
          );
        },
      );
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
    final Map map = jsonDecode(reply);
    print('replyPUT $reply');
    if (response.statusCode == 200) {
      return map;
    } else {
      throw map['errors'] ?? 'Error Desconocido';
    }
  }
}
