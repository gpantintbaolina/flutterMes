import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/modules_actives.dart';
import 'package:flutter_application_1/interfaces_frontend/dashboard_section.dart';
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
import 'package:provider/provider.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/components/article_code_search_sheet.dart';
import 'package:flutter_application_1/components/notification_bell_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/provider/notification_provider.dart';
import 'package:flutter_application_1/services/firebase_notifications.dart';
import 'package:in_app_update/in_app_update.dart';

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
  List<DashboardSection> sections = [];
  Set<int> aa = {};
  bool reloadMenu = true;

  void _onNotifEvent() {
    if (!mounted) return;
    final provider = Provider.of<NotificationProvider>(context, listen: false);

    if (provider.pendingReload) {
      provider.clearPendingReload();
      final mesProvider =
          Provider.of<MesDataTableToolsProvider>(context, listen: false);
      mesProvider.reload(!mesProvider.statusReload);
    }

    final event = provider.pendingSystemEvent;
    if (event == null) return;
    provider.clearSystemEvent();
    final color = switch (event.type) {
      'error' => Colors.red,
      'warning' => Colors.orange,
      'info' => Colors.blue,
      _ => Colors.green,
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: color,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (event.title.isNotEmpty)
              Text(event.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
            if (event.body.isNotEmpty)
              Text(event.body, style: const TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );
  }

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

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      handleModules();

      // Esperar a que prefs esté cargado para tener user.id y tenant correctos
      final prefs =
          Provider.of<SharedPreferencesProvider>(context, listen: false);
      await prefs.init();
      if (!mounted) return;

      Provider.of<TenantClientProvider>(context, listen: false)
          .updateTenantClient(prefs.justTenant);
      // ignore: use_build_context_synchronously
      checkDirectUpdate2();
      // ignore: use_build_context_synchronously
      NotificationService.initialize(context);

      // ignore: use_build_context_synchronously
      final notifProvider =
          Provider.of<NotificationProvider>(context, listen: false);
      notifProvider.connect(
        userId: prefs.user.id,
        room: prefs.justTenant,
        socketBaseUrl: 'https://socket.${domainDefine.replaceAll('/', '')}',
      );
      notifProvider.addListener(_onNotifEvent);
    });
  }

  @override
  void dispose() {
    Provider.of<NotificationProvider>(context, listen: false)
        .removeListener(_onNotifEvent);
    super.dispose();
  }

  update() async {}

  Future<void> checkDirectUpdate2() async {
    if (!Platform.isAndroid) return;
    try {
      final updateInfo = await InAppUpdate.checkForUpdate();
      if (updateInfo.updateAvailability == UpdateAvailability.updateAvailable) {
        await InAppUpdate.performImmediateUpdate();
      }
    } catch (_) {}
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

      // Cargar config desde backend (silencioso si falla)
      // ignore: use_build_context_synchronously
      await Provider.of<SharedPreferencesProvider>(context, listen: false)
          .loadMenuConfigFromBackend(context);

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

      final loadedSections = await Provider.of<SharedPreferencesProvider>(
              // ignore: use_build_context_synchronously
              context,
              listen: false)
          .getSections();

      setState(() {
        currentModules = sorted;
        sections = loadedSections;
      });
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalError(NetworkConstants.timeoutUserMessage));
      }
    } on SocketException {
      // if (mounted) {
      //   final pref =
      //       Provider.of<SharedPreferencesProvider>(context, listen: false);
      //   await pref.close();
      //   Navigator.pushReplacement(
      //     context,
      //     MaterialPageRoute(builder: (context) => const LoginPage()),
      //   );
      // }
    } on String catch (e) {
      // urlTokenDie ya navegó al login cuando es sesión expirada — no reintentar
      if (e == 'Tu sesión ha expirado') return;
      if (!mounted) return;
      if (reloadMenu) {
        setState(() {
          reloadMenu = false;
        });
        handleModules();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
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
    final provider =
        Provider.of<SharedPreferencesProvider>(context, listen: false);
    provider.saveModuleOrder(currentModules.map((m) => m.key).toList());
    provider.syncMenuConfigToBackend(context);
  }

  // -- Helpers secciones --

  List<Module> _modulesForSection(DashboardSection section) {
    final List<Module> result = [];
    for (final key in section.moduleKeys) {
      final mod = currentModules.cast<Module?>().firstWhere(
            (m) => m!.key == key,
            orElse: () => null,
          );
      if (mod != null) result.add(mod);
    }
    return result;
  }

  List<Module> _ungroupedModules() {
    final allAssigned = sections.expand((s) => s.moduleKeys).toSet();
    return currentModules.where((m) => !allAssigned.contains(m.key)).toList();
  }

  void _onReorderInSection(int sectionIdx, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    setState(() {
      final key = sections[sectionIdx].moduleKeys.removeAt(oldIndex);
      sections[sectionIdx].moduleKeys.insert(newIndex, key);
    });
    _saveSections();
  }

  void _onReorderUngrouped(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final ungrouped = _ungroupedModules();
    setState(() {
      final mod = ungrouped.removeAt(oldIndex);
      ungrouped.insert(newIndex, mod);
      // Reconstruir currentModules: secciones primero, luego ungrouped
      final allAssigned = sections.expand((s) => s.moduleKeys).toSet();
      final assigned =
          currentModules.where((m) => allAssigned.contains(m.key)).toList();
      currentModules = [...assigned, ...ungrouped];
    });
    final provider =
        Provider.of<SharedPreferencesProvider>(context, listen: false);
    provider.saveModuleOrder(currentModules.map((m) => m.key).toList());
    provider.syncMenuConfigToBackend(context);
  }

  void _saveSections() {
    final provider =
        Provider.of<SharedPreferencesProvider>(context, listen: false);
    provider.saveSections(sections);
    provider.saveModuleOrder(currentModules.map((m) => m.key).toList());
    provider.syncMenuConfigToBackend(context);
  }

  void _showSectionManager() {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setDialogState) {
          final ungrouped = _ungroupedModules();
          return AlertDialog(
            title: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Icon(Icons.close),
                ),
                const Expanded(
                  child: Text('Gestionar secciones',
                      style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Lista de secciones reordenable
                    ReorderableListView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      onReorder: (oldIndex, newIndex) {
                        if (newIndex > oldIndex) newIndex--;
                        setState(() {
                          final s = sections.removeAt(oldIndex);
                          sections.insert(newIndex, s);
                        });
                        setDialogState(() {});
                        _saveSections();
                      },
                      children: [
                        for (int si = 0; si < sections.length; si++)
                          Card(
                            key: ValueKey('section_${sections[si].name}_$si'),
                            child: ExpansionTile(
                              leading: ReorderableDragStartListener(
                                index: si,
                                child: const Icon(Icons.drag_handle),
                              ),
                              title: Text(sections[si].name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 20),
                                    onPressed: () {
                                      final ctrl = TextEditingController(
                                          text: sections[si].name);
                                      showDialog(
                                        context: ctx,
                                        builder: (c) => AlertDialog(
                                          title:
                                              const Text('Renombrar sección'),
                                          content: TextField(
                                            controller: ctrl,
                                            autofocus: true,
                                            decoration: const InputDecoration(
                                              labelText: 'Nombre',
                                              border: OutlineInputBorder(),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(c),
                                              child: const Text('Cancelar'),
                                            ),
                                            ElevatedButton(
                                              onPressed: () {
                                                if (ctrl.text
                                                    .trim()
                                                    .isNotEmpty) {
                                                  setState(() {
                                                    sections[si].name =
                                                        ctrl.text.trim();
                                                  });
                                                  setDialogState(() {});
                                                  _saveSections();
                                                  Navigator.pop(c);
                                                }
                                              },
                                              child: const Text('Guardar'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete,
                                        size: 20, color: Colors.red),
                                    onPressed: () {
                                      setState(() {
                                        sections.removeAt(si);
                                      });
                                      setDialogState(() {});
                                      _saveSections();
                                    },
                                  ),
                                ],
                              ),
                              children: [
                                // Modulos de esta seccion
                                for (final key in sections[si].moduleKeys) ...[
                                  ListTile(
                                    dense: true,
                                    title: Text(_moduleNameByKey(key)),
                                    trailing: IconButton(
                                      icon: const Icon(
                                          Icons.remove_circle_outline,
                                          size: 20),
                                      onPressed: () {
                                        setState(() {
                                          sections[si].moduleKeys.remove(key);
                                        });
                                        setDialogState(() {});
                                        _saveSections();
                                      },
                                    ),
                                  ),
                                ],
                                // Boton agregar modulo
                                TextButton.icon(
                                  onPressed: () {
                                    _showAddModuleDialog(
                                        ctx, si, setDialogState);
                                  },
                                  icon: const Icon(Icons.add),
                                  label: const Text('Agregar módulo'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Boton crear seccion
                    ElevatedButton.icon(
                      onPressed: () {
                        final ctrl = TextEditingController();
                        showDialog(
                          context: ctx,
                          builder: (c) => AlertDialog(
                            title: const Text('Nueva sección'),
                            content: TextField(
                              controller: ctrl,
                              autofocus: true,
                              decoration: const InputDecoration(
                                labelText: 'Nombre de la sección',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c),
                                child: const Text('Cancelar'),
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  if (ctrl.text.trim().isNotEmpty) {
                                    setState(() {
                                      sections.add(DashboardSection(
                                        name: ctrl.text.trim(),
                                        moduleKeys: [],
                                      ));
                                    });
                                    setDialogState(() {});
                                    _saveSections();
                                    Navigator.pop(c);
                                  }
                                },
                                child: const Text('Crear'),
                              ),
                            ],
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Crear sección'),
                    ),
                    // Modulos sin seccion
                    if (ungrouped.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text('Módulos sin sección:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14)),
                      for (final mod in ungrouped)
                        ListTile(
                          dense: true,
                          title: Text(changerNameModule(
                              key: mod.key, originalName: mod.name)),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  void _showAddModuleDialog(
      BuildContext ctx, int sectionIdx, StateSetter setDialogState) {
    final allAssigned = sections.expand((s) => s.moduleKeys).toSet();
    final available =
        currentModules.where((m) => !allAssigned.contains(m.key)).toList();
    showDialog(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Agregar módulo'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: available.length,
            itemBuilder: (_, i) {
              return ListTile(
                title: Text(changerNameModule(
                    key: available[i].key, originalName: available[i].name)),
                onTap: () {
                  setState(() {
                    sections[sectionIdx].moduleKeys.add(available[i].key);
                  });
                  setDialogState(() {});
                  _saveSections();
                  Navigator.pop(c);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  String _moduleNameByKey(String key) {
    final mod = currentModules.cast<Module?>().firstWhere(
          (m) => m!.key == key,
          orElse: () => null,
        );
    if (mod != null) {
      return changerNameModule(key: mod.key, originalName: mod.name);
    }
    return key;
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
            if (user.justTenant == 'lipasam' || user.justTenant == 'demosga')
              ButtonIconComponent(
                color: Theme.of(context).colorScheme.onSecondary,
                icon: Icons.qr_code_scanner,
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  builder: (_) => const ArticleCodeSearchSheet(),
                ),
              ),
            NotificationBellComponent(
              color: Theme.of(context).colorScheme.onSecondary,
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
                          ButtonElevatorComponent(
                              onPressed: () {
                                Navigator.pop(context);
                                _showSectionManager();
                              },
                              colorString:
                                  Theme.of(context).colorScheme.onSecondary,
                              child: 'Gestionar secciones'),
                          ButtonElevatorComponent(
                              onPressed: () async {
                                Navigator.pop(context);
                                await NotificationService.initialize(context);
                              },
                              colorString:
                                  Theme.of(context).colorScheme.onSecondary,
                              child: 'Activar notificaciones'),
                        ],
                      ));
                }),
          ],
          widgetList: [
            SafeArea(
              child: Center(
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
                              longitudMaxima: 22),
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
                      if (sections.isEmpty)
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
                                      key: module.key,
                                      originalName: module.name),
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
                      if (sections.isNotEmpty) ...[
                        for (int si = 0; si < sections.length; si++) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 8),
                            child: Row(
                              children: [
                                Icon(Icons.folder_outlined,
                                    size: 18,
                                    color:
                                        Theme.of(context).colorScheme.primary),
                                const SizedBox(width: 8),
                                Text(
                                  sections[si].name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                          ReorderableListView(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            onReorder: (oldIdx, newIdx) =>
                                _onReorderInSection(si, oldIdx, newIdx),
                            children: [
                              for (final module
                                  in _modulesForSection(sections[si]))
                                ReorderableDragStartListener(
                                  key: ValueKey(
                                      '${sections[si].name}_${module.key}'),
                                  index: _modulesForSection(sections[si])
                                      .indexOf(module),
                                  child: ButtonElevatorComponent(
                                    child: changerNameModule(
                                        key: module.key,
                                        originalName: module.name),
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
                        ],
                        if (_ungroupedModules().isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 8),
                            child: Row(
                              children: [
                                Icon(Icons.apps,
                                    size: 18,
                                    color:
                                        Theme.of(context).colorScheme.primary),
                                const SizedBox(width: 8),
                                const Text(
                                  'Otros',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                          ReorderableListView(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            onReorder: _onReorderUngrouped,
                            children: [
                              for (final module in _ungroupedModules())
                                ReorderableDragStartListener(
                                  key: ValueKey('ungrouped_${module.key}'),
                                  index: _ungroupedModules().indexOf(module),
                                  child: ButtonElevatorComponent(
                                    child: changerNameModule(
                                        key: module.key,
                                        originalName: module.name),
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
                        ],
                      ],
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
            ),
          ]);
    });
  }
}
