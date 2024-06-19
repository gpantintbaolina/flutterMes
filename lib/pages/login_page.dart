import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/button_large_component.dart';
import 'package:flutter_application_1/components/loader_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:go_router/go_router.dart';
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

  handleInit() async {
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
    try {
      final config =
          Provider.of<SharedPreferencesProvider>(context, listen: false);
      await config.updateTenant('');
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().postUrl(
          context: context,
          urlPath: 'api/v1/tenant/user2',
          loader: false,
          jsonData: {'email': email.text});
      // api/v1/login
      if (response['data'] == null) {
        throw 'Correo o contraseña incorrecto';
      } else {
        if (mounted) {
          await config.updateTenant(
              'https://${response['data']['tenancy']}.tenant.$domainDefine');
          // ignore: use_build_context_synchronously
          final response2 = await GetHttpClientCustom().postUrl(
              context: context,
              urlPath: 'api/v1/login',
              loader: false,
              jsonData: {
                'email': email.text,
                'password': password.text,
                'remember': false
              });
          final pref = await SharedPreferences.getInstance();
          pref.setString('user', jsonEncode(response2['data']));
          pref.setString('tokenUser', response2['data']['access_token']);
          config.init();
          if (mounted) context.go('/auth/dashboard/1');
        }
      }
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
    if (mounted) {
      closeDialog(context);
    }
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: const BaseAppBar(),
        resizeToAvoidBottomInset: true,
        body: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: SingleChildScrollView(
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
                    label: 'gp_email',
                    controller: email,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: TextFieldComponent(
                      label: 'MSINPUT02',
                      putBorder: true,
                      controller: password,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: ButtonElevatorComponent(
                        colorString: Theme.of(context).colorScheme.surface,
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
        ));
  }
}
