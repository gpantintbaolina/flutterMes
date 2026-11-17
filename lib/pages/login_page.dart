import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/config/version.dart';
import 'package:flutter_application_1/final/box_constraints.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/user.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/saved_credentials_service.dart';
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
  bool rememberCredentials = false;

  /// Usuario recordado: se muestra la tarjeta "Hola, ..." en lugar del campo
  /// de correo.
  String? rememberedUser;

  /// Si el login con la contraseña guardada falla (p.ej. se cambió), se vuelve
  /// a mostrar el campo de contraseña para poder escribir la nueva.
  bool savedPasswordFailed = false;

  Future<void> _loadSavedCredentials() async {
    final saved = await SavedCredentialsService.instance.read();
    if (saved == null || !mounted) return;
    setState(() {
      email.text = saved.email;
      password.text = saved.password;
      rememberCredentials = true;
      rememberedUser = saved.email;
    });
  }

  /// "¿No eres tú?": olvida las credenciales y vuelve al formulario normal.
  Future<void> _forgetRememberedUser() async {
    await SavedCredentialsService.instance.clear();
    if (!mounted) return;
    setState(() {
      rememberedUser = null;
      savedPasswordFailed = false;
      rememberCredentials = false;
      email.clear();
      password.clear();
    });
  }

  String _initials(String user) {
    final name = user.split('@').first.trim();
    if (name.isEmpty) return '?';
    final parts =
        name.split(RegExp(r'[.\s_\-]+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  Widget _rememberedUserCard(BuildContext context, String user) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Container(
        key: ValueKey(user),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: scheme.primary,
                  child: Text(
                    _initials(user),
                    style: TextStyle(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hola, ${user.split('@').first}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.contains('@') ? user : 'Sesión recordada',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.outline),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.verified_user_outlined, color: scheme.primary),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _forgetRememberedUser,
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: const Text('¿No eres tú?'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rememberSwitch(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
      ),
      child: SwitchListTile.adaptive(
        value: rememberCredentials,
        onChanged: (v) => setState(() => rememberCredentials = v),
        secondary: Icon(
          rememberCredentials ? Icons.lock_outline : Icons.lock_open_outlined,
          color: scheme.primary,
        ),
        title: const Text('Recordar credenciales'),
        subtitle: Text(
          'Se guardan cifradas en este dispositivo',
          style: TextStyle(color: scheme.outline, fontSize: 12),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        dense: true,
      ),
    );
  }

  Future<void> _persistCredentials() async {
    if (rememberCredentials) {
      await SavedCredentialsService.instance
          .save(email: email.text.trim(), password: password.text);
    } else {
      await SavedCredentialsService.instance.clear();
    }
  }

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
    // Un 401 en el propio login (p.ej. contraseña incorrecta) haría que
    // postUrl redirija a una LoginPage nueva, perdiendo el estado de esta
    // (y volviendo a ocultar la contraseña recordada). Desde el login no
    // tiene sentido redirigir al login, así que se bloquea durante el intento.
    isHandlingSessionExpired = true;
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
      if (mounted && rememberedUser != null) {
        setState(() {
          savedPasswordFailed = true;
          password.clear();
        });
      }
      if (mounted) {
        final String message;
        if (e == 'Tu sesión ha expirado') {
          // 401 del endpoint de login = credenciales inválidas.
          message = 'Correo o contraseña incorrectos';
        } else if (e is String) {
          message = e;
        } else if (e is DioException) {
          message = errorMessage(e);
        } else {
          message = 'Error al iniciar sesión';
        }
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(message));
      }
    } finally {
      isHandlingSessionExpired = false;
    }
    final userC = currentUser(context: context);
    print('${userC.user.id} ${userC.tenant}');
    if (userC.user.id != -1 && userC.tenant != '') {
      // Solo se guardan tras un login correcto.
      await _persistCredentials();
      if (!mounted) return;
      handleDash();
    }
  }

  @override
  void initState() {
    super.initState();
    // El usuario llegó al login: permitir futuras redirecciones por sesión
    // expirada (el guard evita apilar LoginPages durante el redirect).
    isHandlingSessionExpired = false;
    _loadSavedCredentials();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SharedPreferencesProvider>(
      builder: (context, value, child) {
        return Scaffold(
            appBar: BaseAppBar(
              goBackBool: false,
              centerTitle: true,
              titleCode: 'v$currentVersion',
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
                        if (rememberedUser != null)
                          _rememberedUserCard(context, rememberedUser!)
                        else
                          TextFieldComponent(
                            label: 'Correo o Usuario',
                            controller: email,
                          ),
                        // Con credenciales recordadas no se muestra la
                        // contraseña: sigue en el controller para el login.
                        if (rememberedUser == null || savedPasswordFailed)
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
                          child: _rememberSwitch(context),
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
