import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/loader_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:provider/provider.dart';

class GetHttpClientCustom {
  final HttpClient httpClient = HttpClient();

  getUrl(
      {required BuildContext context, required urlPath, loader = true}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
    // https: //demogmao.tenant.preprod-dynamic.getassets-e.com/api/v1/personal/staff/list
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    final Uri choiceTenant = tenant == ''
        ? Uri.parse('http://$domainDefine$urlPath')
        : Uri.parse(tenant + urlPath);
    if (loader == true) {
      showDialog(
        // barrierDismissible: false,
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
        ? Uri.parse('http://$domainDefine$urlPath')
        : Uri.parse(tenant + urlPath);
    if (loader == true) {
      showDialog(
        // barrierDismissible: false,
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
    print('mapmapmapmap $map');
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
      loader = true}) async {
    final tokenUser =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tokenNew;
    // https: //demogmao.tenant.preprod-dynamic.getassets-e.com/api/v1/personal/staff/list
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
    final Uri choiceTenant = tenant == ''
        ? Uri.parse('http://$domainDefine$urlPath')
        : Uri.parse(tenant + urlPath);
    if (loader == true) {
      showDialog(
        // barrierDismissible: false,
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
    HttpClientResponse response = await request.close();
    if (loader == true) {
      // ignore: use_build_context_synchronously
      closeDialog(context);
    }
    final reply = await response.transform(utf8.decoder).join();
    final Map map = jsonDecode(reply);

    if (response.statusCode == 200) {
      return map;
    } else {
      throw map['errors'] ?? 'Error Desconocido';
    }
  }
}
