import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
import 'package:flutter_application_1/components/text_button_with_icon_bool.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';
import 'package:flutter_application_1/repository/gmao_offline_repository.dart';
import 'package:provider/provider.dart';

class GmaoOperationsPage extends StatefulWidget {
  const GmaoOperationsPage({super.key});

  @override
  State<GmaoOperationsPage> createState() => _GmaoOperationsPageState();
}

class _GmaoOperationsPageState extends State<GmaoOperationsPage> {
  final List<String> labels = [
    'En proceso',
    'Todos',
  ];
  String all = 'En proceso';
  String simpleFilter = '';
  String urlGetDynamic = 'api/v1/gmao/order2/app/list';
  bool reloader = true;
  bool reset = true;
  int _syncTrigger = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeSyncQueue());
  }

  Future<void> _maybeSyncQueue() async {
    if (!mounted) return;
    final connectivity =
        Provider.of<ConnectivityProvider>(context, listen: false);
    final repo = Provider.of<GmaoOfflineRepository>(context, listen: false);
    if (!connectivity.isOnline) return;
    final pending = await repo.pendingSyncCount();
    if (pending == 0) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sincronizando $pending cambios…')));
    final result = await repo.processSyncQueue(context);
    if (!mounted) return;
    setState(() => _syncTrigger++);
    final synced = result['synced'] ?? 0;
    final failed = result['failed'] ?? 0;
    if (failed > 0) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          'Sincronizados $synced; $failed fallaron. Puedes pulsar "Sincronizar" para reintentar.'));
    } else if (synced > 0) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
          'Sincronización completada: $synced cambios.'));
    }
  }

  Widget _buildSyncButton(GmaoOfflineRepository repo) {
    return FutureBuilder<int>(
      key: ValueKey<int>(_syncTrigger),
      future: repo.pendingSyncCount(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || (snapshot.data ?? 0) == 0) {
          return const SizedBox.shrink();
        }
        final count = snapshot.data!;
        return Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Sincronizar $count cambios ahora',
            onPressed: () async {
              await _maybeSyncQueue();
            },
          ),
        );
      },
    );
  }

  Map formatElement(dynamic element) {
    return {
      'gp_id': element['id'] ?? '',
      'Fecha de inicio': element['start_date'] ?? '',
      'MSDRLS07': element['individual']?['asset']?['name_asset'] ?? '',
      'gp_hours_estimated': element['estimated_time'] ?? '',
      'Solicitante': element['staff']?['fullname'] ?? '',
      'gp_priority': element['priority']?['name_priority'] ?? '',
      'MSINPUT05': element['description_order'] ?? '',
      'Tipo de mantenimiento': element['type']?['name_maintenancetype'] ?? '',
      'gp_state': element['status']?['name_status'] ?? ''
    };
  }

  @override
  Widget build(BuildContext context) {
    return Selector<ConnectivityProvider, bool>(
      selector: (_, c) => c.isOnline,
      builder: (context, isOnline, _) {
        return Consumer<MesDataTableToolsProvider>(
            builder: (context2, mesDataTableTools, child) {
          return Consumer<TenantClientProvider>(
              builder: (context3, tenantClientProvider, child) {
            return Consumer<GmaoOfflineRepository>(
              builder: (context, repo, __) {
                if (!isOnline) {
                  final statusColors = <String, Color>{
                    'En Ejecución': Colors.orange,
                    'En Pausa': Colors.purple,
                    'Completada': Colors.teal,
                    'Por iniciar': Theme.of(context).colorScheme.primary,
                    ...tenantClientProvider.hasToHideComponent(
                            'gmao_operations_list', 'btn_fin_de_jornada')
                        ? {}
                        : {'Fin de Jornada': Colors.green},
                  };
                  return _OfflineOperationsList(
                    format: formatElement,
                    onTap: (element) async {
                      await RoutesV2().gmaoViewTechnicalTimers(
                          id: element['gp_id'], context: context);
                      setState(() => reloader = !reloader);
                    },
                    filterMode: all == labels[0] ? 'app/list' : 'list',
                    repository: repo,
                    statusColors: statusColors,
                  );
                }
                return PopScope(
                  child: MesDataTablePage(
                    codeTitle: 'Órdenes pendientes',
                    urlGet: urlGetDynamic,
                    widgetsAppbar: [_buildSyncButton(repo)],
                    simpleFilter: simpleFilter,
                    reload: reloader,
                    longstring: 500,
                    onListLoaded: (list) {
                      repo.saveOrdersListToCache(
                        list.map((e) => Map<String, dynamic>.from(e)).toList(),
                        filterMode: all == labels[0] ? 'app/list' : 'list',
                      );
                    },
                    coloring: ColorsCards(key: 'gp_state', colors: {
                      'En Ejecución': Colors.orange,
                      'En Pausa': Colors.purple,
                      'Completada': Colors.teal,
                      'Por iniciar': Theme.of(context).colorScheme.primary,
                      ...tenantClientProvider.hasToHideComponent(
                              'gmao_operations_list', 'btn_fin_de_jornada')
                          ? {}
                          : {
                              'Fin de Jornada': Colors.green,
                            }
                    }),
                    onClick: (element) async {
                      await RoutesV2().gmaoViewTechnicalTimers(
                          id: element['gp_id'], context: context);
                      setState(() => reloader = !reloader);
                    },
                    listHeadersWidgets: [
                      tenantClientProvider.hasToHideComponent(
                              'gmao_operations_list', 'tab_list')
                          ? SizedBox.shrink()
                          : Wrap(
                              runSpacing: -5,
                              spacing: -5,
                              children: [
                                TextButtonWithIconBool(
                                    label: labels[0],
                                    onClick: (a) {
                                      setState(() {});
                                      urlGetDynamic =
                                          'api/v1/gmao/order2/app/list';
                                      all = labels[0];
                                    },
                                    enable: all == labels[0]),
                                TextButtonWithIconBool(
                                    label: labels[1],
                                    onClick: (a) {
                                      setState(() {
                                        urlGetDynamic =
                                            'api/v1/gmao/order2/list';
                                        all = labels[1];
                                      });
                                    },
                                    enable: all == labels[1]),
                              ],
                            )
                    ],
                    format: formatElement,
                  ),
                );
              },
            );
          });
        });
      },
    );
  }
}

/// Lista de órdenes desde caché cuando no hay conexión.
class _OfflineOperationsList extends StatelessWidget {
  const _OfflineOperationsList({
    required this.format,
    required this.onTap,
    required this.filterMode,
    required this.repository,
    required this.statusColors,
  });

  final Map Function(dynamic) format;
  final void Function(Map) onTap;
  final String filterMode;
  final GmaoOfflineRepository repository;
  final Map<String, Color> statusColors;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseAppBar(
        titleCode: 'Órdenes pendientes (sin conexión)',
        goBackBool: true,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: repository.getOrdersListFromCache(filterMode: filterMode),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
                child: Text('Error: ${snapshot.error}',
                    textAlign: TextAlign.center));
          }
          final list = snapshot.data ?? [];
          if (list.isEmpty) {
            return const Center(
              child: Text(
                'No hay órdenes en caché. Conecta a internet y abre esta pantalla para descargarlas.',
                textAlign: TextAlign.center,
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (context, index) {
              final raw = list[index];
              final formatted = format(raw);
              // ID: desde raw (caché) o desde formatted
              final orderId =
                  raw['id']?.toString() ?? formatted['gp_id']?.toString() ?? '';
              // Estado: puede venir como objeto {name_status: '...'} o como string
              final status = (raw['status'] is Map
                      ? (raw['status'] as Map)['name_status']?.toString()
                      : raw['status']?.toString()) ??
                  formatted['gp_state']?.toString() ??
                  '';
              final location = formatted['MSDRLS07']?.toString() ??
                  raw['individual']?['asset']?['name_asset']?.toString() ??
                  '';
              final cardColor =
                  statusColors[status] ?? Theme.of(context).colorScheme.surface;
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                color: cardColor,
                child: ListTile(
                  title: Text(
                    formatted['MSINPUT05']?.toString() ?? 'Orden',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    orderId.isNotEmpty
                        ? 'ID $orderId · $status · $location'
                        : '$status · $location',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onTap(formatted),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
