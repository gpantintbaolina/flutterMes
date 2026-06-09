import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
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
  final List<_OpTab> _tabs = const [
    _OpTab(
      label: 'Mis OTs',
      icon: Icons.timelapse_rounded,
      url: 'api/v1/gmao/order2/app/list',
      moreFilters: '',
      filterMode: 'app/list',
    ),
    _OpTab(
      label: 'Todos',
      icon: Icons.list_alt_rounded,
      url: 'api/v1/gmao/order2/list',
      moreFilters: '',
      filterMode: 'list',
    ),
  ];
  int _selectedTab = 0;
  String simpleFilter = '';
  String urlGetDynamic = 'api/v1/gmao/order2/app/list';
  String moreFiltersDynamic = '';
  bool reloader = true;
  bool reset = true;
  int _syncTrigger = 0;

  _OpTab get _currentTab => _tabs[_selectedTab];

  void _selectTab(int index) {
    if (_selectedTab == index) return;
    setState(() {
      _selectedTab = index;
      urlGetDynamic = _tabs[index].url;
      moreFiltersDynamic = _tabs[index].moreFilters;
    });
  }

  Widget _buildTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          for (int i = 0; i < _tabs.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _TabPill(
                label: _tabs[i].label,
                icon: _tabs[i].icon,
                selected: _selectedTab == i,
                onTap: () => _selectTab(i),
              ),
            ),
        ],
      ),
    );
  }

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
                    filterMode: _currentTab.filterMode,
                    repository: repo,
                    statusColors: statusColors,
                  );
                }
                return PopScope(
                  child: MesDataTablePage(
                    codeTitle: 'Órdenes pendientes',
                    urlGet: urlGetDynamic,
                    moreFilters: moreFiltersDynamic,
                    widgetsAppbar: [_buildSyncButton(repo)],
                    simpleFilter: simpleFilter,
                    reload: reloader,
                    longstring: 500,
                    onListLoaded: (list) {
                      repo.saveOrdersListToCache(
                        list.map((e) => Map<String, dynamic>.from(e)).toList(),
                        filterMode: _currentTab.filterMode,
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
                          : Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: _buildTabs(),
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

/// Modelo de cada pestaña de filtro del listado de órdenes.
class _OpTab {
  const _OpTab({
    required this.label,
    required this.icon,
    required this.url,
    required this.moreFilters,
    required this.filterMode,
  });

  final String label;
  final IconData icon;
  final String url;

  /// Filtros extra que se anexan a la URL (ej. `&justMe=true`).
  final String moreFilters;

  /// Modo de filtrado usado para la caché offline (`app/list` o `list`).
  final String filterMode;
}

/// Pestaña tipo "pill" con animación de selección.
class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color fg = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(100),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary
                : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
