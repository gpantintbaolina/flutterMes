import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';

import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/modules_actives.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/interfaces_frontend/menu_interface.dart';
import 'package:flutter_application_1/lang/global.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _DashboardPageState createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  // DashboardPage _player = DashboardPage();
  double currentSeg = 0;
  List<Module> currentModules = [];

  logOut() async {
    final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
    if (mounted) {
      user.close();
      context.go('/login');
    }
  }

  @override
  void initState() {
    super.initState();

    handleModules();
  }

  handleModules() async {
    await Provider.of<SharedPreferencesProvider>(context, listen: false).init();
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        urlPath: 'api/v1/auths2/config/modules?auth_user=true',
        // loader: false,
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

      setState(() {
        currentModules = listModulesActives;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleLogOut(SharedPreferencesProvider user) async {
    try {
      await GetHttpClientCustom().getUrl(
        context: context,
        urlPath: 'api/v1/logout',
        // loader: false,
      );
      user.close();
      if (mounted) context.go('/');
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Color background = Theme.of(context).colorScheme.background;
    return Consumer<SharedPreferencesProvider>(
        builder: (context2, user, child) {
      return ScaffoldGetAssetsComponent(
          codeTitle: 'MSDRL01',
          goBack: false,
          padding: 0,
          widgetList: [
            Container(
              height: MediaQuery.of(context).size.height - 48,
              width: MediaQuery.of(context).size.width,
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
                            'https://api.admin.preprod-dynamic.getassets-e.com/api/v1/company/${user.justTenant}/logo.png',
                            scale: 5,
                            errorBuilder: (context, error, stackTrace) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                  Center(
                      child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: TitleComponent(
                      textContent:
                          reduceString(user.user.username, longitudMaxima: 16),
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
                  Expanded(
                    child: ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: currentModules.length,
                      itemBuilder: (context, index) {
                        final Module module = currentModules.elementAt(index);
                        return ButtonElevatorComponent(
                          child: module.name,
                          colorString: Theme.of(context).colorScheme.background,
                          onPressed: () {
                            final String tpye =
                                modulesActives[module.key] ?? 'list';
                            context.go('/auth/module/${module.key}/$tpye');
                          },
                        );
                        // return TextButton(
                        //     onPressed: () {
                        //       context.go('/auth/module/${module.key}/list');
                        //     },
                        //     child: TextSingleComponent(textContent: module.name));
                      },
                    ),
                  ),
                  ButtonElevatorComponent(
                    colorBg: Theme.of(context).colorScheme.onBackground,
                    colorString: Theme.of(context).colorScheme.background,
                    onPressed: () {
                      handleLogOut(user);
                    },
                    child: 'Cerrar sesión',
                  ),
                ],
              ),
            ),
          ]);
    });
  }
}
