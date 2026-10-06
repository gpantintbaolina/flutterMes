import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/box_constraints.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/user.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/telemetry/telemetry_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool loader = true;
  TextEditingController email = TextEditingController();
  TextEditingController password = TextEditingController();
  bool visibilityPassword = true;

  handleDash() {
    // Pop la LoginPage del stack antes de navegar al Dashboard.
    // Sin este pop, cuando urlTokenDie hace `await logIn()` esperando a que
    // LoginPage sea eliminada del stack, el await nunca se resuelve y
    // dispara el timeout de 12s mostrando "Sin respuesta del servidor".
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    RoutesV2().dashboardPage(context: context);
  }

  handleInit() async {
    try {
      final config =
          Provider.of<SharedPreferencesProvider>(context, listen: false);
      await config.updateTenant('');
      await config.close();
      final response = await GetHttpClientCustom().postUrl(
          // ignore: use_build_context_synchronously
          context: context,
          urlPath: 'api/v1/tenant/user2',
          loader: true,
          jsonData: {'email': email.text});
      // api/v1/login
      if (response['data'] == null) {
        throw DioException(
            requestOptions: RequestOptions(),
            message: 'Correo o contraseña incorrecto');
      } else {
        if (mounted) {
          await config.updateTenant(
              'https://${response['data']['tenancy']}.tenant.$domainDefine');
          final response2 = await GetHttpClientCustom().postUrl(
              // ignore: use_build_context_synchronously
              context: context,
              urlPath: 'api/v1/login',
              loader: true,
              jsonData: {
                'email': email.text,
                'password': password.text,
                'remember': false
              });
          final pref = await SharedPreferences.getInstance();
          await pref.setString('user', jsonEncode(response2['data']));
          await pref.setString('tokenUser', response2['data']['access_token']);
          await config.init();
          if (config.user.id != -1) {
            await TelemetryService.instance
                .startSession(userId: config.user.id);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            e is String ? e : errorMessage(e as DioException)));
      }
    }
    final userC = currentUser(context: context);
    print('${userC.user.id} ${userC.tenant}');
    if (userC.user.id != -1 && userC.tenant != '') {
      handleDash();
    }
  }

  @override
  void initState() {
    super.initState();
    // El usuario llegó al login: permitir futuras redirecciones por sesión
    // expirada (el guard evita apilar LoginPages durante el redirect).
    isHandlingSessionExpired = false;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SharedPreferencesProvider>(
      builder: (context, value, child) {
        return Scaffold(
            appBar: const BaseAppBar(
              goBackBool: false,
            ),
            resizeToAvoidBottomInset: true,
            body: Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: SingleChildScrollView(
                  child: Container(
                    constraints: box,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 250,
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Image.network(
                              'https://i.ibb.co/tDB6Xbz/assets-e-version-original-fondo-transparente.png'),
                        ),
                        TextFieldComponent(
                          label: 'Correo o Usuario',
                          controller: email,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 16.0),
                          child: TextFieldComponent(
                            label: 'MSINPUT02',
                            putBorder: true,
                            obscureText: visibilityPassword,
                            controller: password,
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() {
                                  visibilityPassword = !visibilityPassword;
                                });
                              },
                              icon: Icon(
                                visibilityPassword == false
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            maxLines: 1,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 16.0),
                          child: ButtonElevatorComponent(
                              colorString:
                                  Theme.of(context).colorScheme.surface,
                              // labelText: traslate(context: context, code: ''),
                              child: 'MSAUTH01',
                              onPressed: () {
                                handleInit();
                              }),
                        )
                      ],
                    ),
                  ),
                ),
              ),
            ));
      },
    );
  }
}
