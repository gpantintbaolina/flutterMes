import 'dart:async';
import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/config/modules_actives.dart';
import 'package:flutter_application_1/config/network_constants.dart';
import 'package:flutter_application_1/config/version.dart';
import 'package:flutter_application_1/final/box_constraints.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/interfaces_frontend/menu_interface.dart';
import 'package:flutter_application_1/lang/global.dart';
import 'package:flutter_application_1/pages/login_page.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:provider/provider.dart';
import 'package:flutter_application_1/final/error_message.dart';

Future<void> handleBackgroundMessage(RemoteMessage message) async {
  //
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _DashboardPageState createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  // DashboardPage _player = DashboardPage();
  // AppUpdateInfo? _updateInfo;
  double currentSeg = 0;
  List<Module> currentModules = [];
  Set<int> aa = {};
  bool reloadMenu = true;

  logOut() async {
    final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
    if (mounted) {
      user.close();
      Navigator.popAndPushNamed(context, '/introApp');
    }
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      handleModules();
      final tenant =
          Provider.of<SharedPreferencesProvider>(context, listen: false)
              .justTenant;
      Provider.of<TenantClientProvider>(context, listen: false)
          .updateTenantClient(tenant);
      // No bloquear la UI: comprobar actualización en segundo plano
      checkDirectUpdate2();
    });
  }

  handleNotification() {
    // if (Platform.isAndroid) {
    //   final pushProvider = NotificationFirebase();
    //   pushProvider.initNotifications().then((value) async {
    //     try {
    //       await GetHttpClientCustom().patchUrlDio(
    //           context: context,
    //           urlPath: 'api/v1/auths2/users/token',
    //           jsonData: {'token': value});
    //       FirebaseMessaging.onBackgroundMessage(handleBackgroundMessage);
    //       FirebaseMessaging.onMessage;
    //       FirebaseMessaging.onMessageOpenedApp;
    //     } on DioException catch (e) {
    //       print(e);
    //     }
    //   });
    // }
  }

  update() async {
    await InAppUpdate.startFlexibleUpdate();
    InAppUpdate.completeFlexibleUpdate().then((value) {}).catchError((a) {
      print(a.toString());
    });
  }

  Future<void> checkForUpdate() async {
    InAppUpdate.checkForUpdate().then((info) {
      setState(() {
        if (info.updateAvailability == UpdateAvailability.updateAvailable) {
          update();
        }
      });
    }).catchError((e) {
      snackBarFinalErrorFull(context: context, e: e.toString());
    });
  }

  Future<void> checkDirectUpdate2() async {
    if (!Platform.isAndroid) return;
    try {
      final updateInfo = await GetHttpClientCustom()
          .getUrlAdmin(
            context: context,
            mounted: mounted,
            urlPath: 'api/v1/apk/$currentVersion',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
      if (updateInfo['data'] == true && mounted) {
        downloadApk();
      }
    } on TimeoutException {
      // Sin respuesta; omitir comprobación de actualización
    } catch (e) {
      print('checkDirectUpdate2: $e');
    }
  }

  downloadApk() {
    // Abrir navegador para descargar el APK
    final domain = 'https://api.admin.${domainDefine}api/v1/download/apk';

    final intent = AndroidIntent(
        action: 'action_view', package: 'com.android.chrome', data: domain);
    intent.launch();
  }

  List<Module> menuConfigDashboard(List<Module> modules) {
    // GET CURRENT TENANT
    /**
     * Debe ordenar los modulos en funcion del tenant activo, toma en cuenta que este el orden base.
     * Pueden tener otros modulos adicionales que se deben agregar al final del listado.
     */
    const sortModulesByTenat = {
      ['demosga', 'lipasam']: [
        'sgav2_orders_lipasam',
        'sgav2_receptions',
        'sgav2_locations',
        'sgav2_incidents',
        'sgav2_article_transfers',
        'sgav2_picking_lipasam',
        'sga_nfc_exchange_actives',
      ]
    };
    final tenant =
        Provider.of<SharedPreferencesProvider>(context, listen: false)
            .justTenant;

    List<Module> sortedModules = [];
    for (var tenantKey in sortModulesByTenat.keys) {
      if (tenantKey.contains(tenant)) {
        final moduleOrder = sortModulesByTenat[tenantKey]!;
        for (var moduleKey in moduleOrder) {
          final module = modules.firstWhere((mod) => mod.key == moduleKey,
              orElse: () => Module(name: '', key: ''));
          if (module.key != '') {
            sortedModules.add(module);
          }
        }
      }
    }
    final additionalModules = modules
        .where((mod) => !sortedModules.any((sorted) => sorted.key == mod.key))
        .toList();
    sortedModules.addAll(additionalModules);
    return sortedModules;
  }

  handleModules() async {
    await Provider.of<SharedPreferencesProvider>(context, listen: false).init();
    try {
      final response = await GetHttpClientCustom()
          .getUrl(
            context: context,
            mounted: true,
            urlPath: 'api/v1/auths2/config/modules?auth_user=true',
          )
          .timeout(
            NetworkConstants.requestTimeout,
            onTimeout: () =>
                throw TimeoutException(NetworkConstants.timeoutMessage),
          );
      final String lang =
          // ignore: use_build_context_synchronously
          Provider.of<SharedPreferencesProvider>(context, listen: false).lang;
      // api/v1/login
      List<Module> modules = [];
      final modulesRaw = response['data'];
      for (var element in modulesRaw) {
        final spitName = element['name'].toString().split(' / ').last;
        final wordExists = globalLang[spitName];
        if (wordExists == null) {
          modules.add(Module(name: spitName, key: element['key']));
        } else {
          modules.add(
              Module(name: wordExists[lang] ?? spitName, key: element['key']));
        }
      }

      final List<Module> listModulesActives = modules
          .where((element) => modulesActives.keys.contains(element.key))
          .toList();

      List<Module> sorted = menuConfigDashboard(listModulesActives);

      final savedOrder = await Provider.of<SharedPreferencesProvider>(
              // ignore: use_build_context_synchronously
              context,
              listen: false)
          .getModuleOrder();

      if (savedOrder.isNotEmpty) {
        final Map<String, Module> byKey = {for (var m in sorted) m.key: m};
        final List<Module> reordered = [];
        for (final key in savedOrder) {
          if (byKey.containsKey(key)) reordered.add(byKey.remove(key)!);
        }
        reordered.addAll(byKey.values);
        sorted = reordered;
      }

      setState(() {
        currentModules = sorted;
      });
      handleNotification();
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalError(NetworkConstants.timeoutUserMessage));
      }
    } on String catch (e) {
      if (reloadMenu) {
        setState(() {
          reloadMenu = false;
        });
        handleModules();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
        }
      }
    }
  }

  handleLogOut(SharedPreferencesProvider user) async {
    try {
      await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/logout',
        // loader: false,
      );
      user.close();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  changerNameModule({required String key, required originalName}) {
    final dictionary = {
      'sgav2_incidents': 'Articulos a validar guardado',
    };
    return dictionary[key] ?? originalName;
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    setState(() {
      final module = currentModules.removeAt(oldIndex);
      currentModules.insert(newIndex, module);
    });
    Provider.of<SharedPreferencesProvider>(context, listen: false)
        .saveModuleOrder(currentModules.map((m) => m.key).toList());
  }

  @override
  Widget build(BuildContext context) {
    Color background = Theme.of(context).colorScheme.surface;
    return Consumer<SharedPreferencesProvider>(
        builder: (context2, user, child) {
      return ScaffoldGetAssetsComponent(
          codeTitle: 'MSDRL01',
          goBack: false,
          padding: 0,
          listWidgetBaseAppBar: [
            // ButtonIconComponent(
            //     color: Theme.of(context).colorScheme.onSecondary,
            //     icon: Icons.update,
            //     onPressed: () {
            //       StoreRedirect.redirect(
            //           // androidAppId: "com.get.assets",
            //           );
            //     }),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: TextSingleComponent(
                textContent: currentVersion,
                fontWeight: FontWeight.bold,
                colorString: Theme.of(context).colorScheme.onSecondary,
              ),
            ),
            ButtonIconComponent(
                color: Theme.of(context).colorScheme.onSecondary,
                icon: Icons.settings,
                onPressed: () {
                  showDialogComponent(context,
                      title: TitleComponent(
                        textContent: 'Opciones',
                        size: 15,
                      ),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ButtonElevatorComponent(
                              colorString:
                                  Theme.of(context).colorScheme.onSecondary,
                              onPressed: () async {
                                Navigator.pop(context);
                                await handleModules();
                                checkDirectUpdate2();
                              },
                              child: 'Recargar Menu'),
                          ButtonElevatorComponent(
                              onPressed: () {
                                Navigator.pop(context);
                                checkDirectUpdate2();
                              },
                              colorString:
                                  Theme.of(context).colorScheme.onSecondary,
                              child: 'Actualizar aplicación'),
                        ],
                      ));
                }),
          ],
          widgetList: [
            Center(
              child: Container(
                // height: MediaQuery.of(context).size.height - 48,
                width: MediaQuery.of(context).size.width,
                constraints: box,
                padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(color: background),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    user.justTenant == ''
                        ? const SizedBox.shrink()
                        : Center(
                            child: Image.network(
                              'https://api.admin.app.getassets-e.com/api/v1/company/${user.justTenant}/logo.png',
                              cacheWidth: 300,
                              cacheHeight: 120,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (context, error, stackTrace) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                    Center(
                        child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      child: TitleComponent(
                        textContent: reduceString(user.user.username,
                            longitudMaxima: 16),
                        size: 20,
                      ),
                    )),
                    const Padding(
                      padding: EdgeInsets.only(top: 16.0),
                      child: TextSingleComponent(
                        textContent: 'Menu:',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ReorderableListView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      onReorder: _onReorder,
                      children: [
                        for (final module in currentModules)
                          ReorderableDragStartListener(
                            key: ValueKey(module.key),
                            index: currentModules.indexOf(module),
                            child: ButtonElevatorComponent(
                              child: changerNameModule(
                                  key: module.key, originalName: module.name),
                              colorString:
                                  Theme.of(context).colorScheme.surface,
                              onPressed: () {
                                final Function tpye =
                                    modulesActives[module.key]!;
                                tpye(context);
                              },
                            ),
                          ),
                      ],
                    ),
                    ButtonElevatorComponent(
                      colorBg: Theme.of(context).colorScheme.onSurface,
                      colorString: Theme.of(context).colorScheme.surface,
                      onPressed: () {
                        handleLogOut(user);
                      },
                      child: 'Cerrar sesión',
                    ),
                  ],
                ),
              ),
            ),
          ]);
    });
  }
}
