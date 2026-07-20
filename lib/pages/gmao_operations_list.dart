import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';
import 'package:flutter_application_1/repository/gmao_offline_repository.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';

// ── Field extractors: config key → raw API value ─────────────────────────────

typedef _FieldExtractor = String Function(Map element);

final Map<String, _FieldExtractor> _kFieldExtractors = {
  'code': (e) => e['id']?.toString() ?? '',
  'title': (e) => e['title']?.toString() ?? '',
  'description': (e) => e['description_order']?.toString() ?? '',
  'status': (e) => e['status'] is Map
      ? (e['status']['name_status']?.toString() ?? '')
      : e['status']?.toString() ?? '',
  'priority': (e) => e['priority'] is Map
      ? (e['priority']['name_priority']?.toString() ?? '')
      : e['priority']?.toString() ?? '',
  'asset': (e) => e['individual']?['asset']?['name_asset']?.toString() ?? '',
  'start_date': (e) => e['start_date']?.toString() ?? '',
  'created_at': (e) => e['created_at']?.toString() ?? '',
  'technician': (e) =>
      e['executor']?['staff']?['fullname']?.toString() ??
      e['staff']?['fullname']?.toString() ??
      '',
  'speciality': (e) =>
      e['speciality']?['name_speciality']?.toString() ??
      e['speciality']?['name']?.toString() ??
      '',
  'building': (e) =>
      e['individual']?['asset']?['buildingtwo']?.toString() ??
      e['individual']?['codeCompany']?.toString() ??
      '',
  'estimated_time': (e) => e['estimated_time']?.toString() ?? '',
  'maintenance_type': (e) =>
      e['type']?['name_maintenancetype']?.toString() ?? '',
};

// ── Config models ─────────────────────────────────────────────────────────────

class _DynTab {
  const _DynTab({required this.key, required this.label});
  final String key;
  final String label;
}

class _CardField {
  const _CardField(
      {required this.key, required this.label, required this.sortOrder});
  final String key;
  final String label;
  final int sortOrder;
}

/// Opción de estado: única fuente de la verdad para el color de la tarjeta,
/// el chip de filtro y el valor que se inyecta en la query (`&status=`).
/// Para añadir o quitar un estado, edita [_GmaoOperationsPageState._statusFilters].
class _StatusFilter {
  const _StatusFilter({
    required this.label, // nombre visible + clave del color (#gp_state)
    required this.value, // valor para &status=
    required this.color, // color de la tarjeta
    this.subKey, // subKey opcional para hasToHideComponent
  });
  final String label;
  final String value;
  final Color color;
  final String? subKey;
}

// ── Page ──────────────────────────────────────────────────────────────────────

class GmaoOperationsPage extends StatefulWidget {
  const GmaoOperationsPage({super.key});

  @override
  State<GmaoOperationsPage> createState() => _GmaoOperationsPageState();
}

class _GmaoOperationsPageState extends State<GmaoOperationsPage> {
  // Hardcoded fallback tabs used when the API returns no enabled tabs
  static const List<_OpTab> _defaultTabs = [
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

  // Config loaded from API
  bool _configsLoaded = false;
  List<_DynTab> _dynTabs = [];
  List<_CardField> _enabledFields = [];

  // Runtime state
  int _selectedTab = 0;
  String simpleFilter = '';
  String urlGetDynamic = 'api/v1/gmao/order2/app/list';
  String moreFiltersDynamic = '';
  bool reloader = true;
  int _syncTrigger = 0;

  // Filtro de estado (chips). null = Todos (comportamiento por defecto).
  String? _selectedStatusValue;
  String _statusFilterQuery = ''; // '' o '&status=<value>'

  bool get _hasDynTabs => _dynTabs.isNotEmpty;

  /// Tenants a los que se les oculta "Fin de Jornada" (coloring + filtro).
  /// Para ocultar el estado a otro tenant, agrega su nombre (en minúsculas)
  /// a esta lista.
  static const List<String> _hideFinDeJornadaTenants = ['pumsa'];

  /// Devuelve true si el tenant actual está en [tenants].
  bool _isTenantHidden(List<String> tenants) {
    final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
    final tenancy = user.justTenant.toString().toLowerCase();
    return tenants.contains(tenancy);
  }

  /// Única fuente de la verdad de los estados: alimenta color de tarjeta,
  /// chips de filtro y valor de query. Respeta el blacklist por tenant.
  List<_StatusFilter> _statusFilters(
      BuildContext context, TenantClientProvider t) {
    final scheme = Theme.of(context).colorScheme;
    final all = <_StatusFilter>[
      _StatusFilter(
          label: 'Por iniciar', value: 'start', color: scheme.primary),
      _StatusFilter(
          label: 'En Ejecución', value: 'in_progress', color: Colors.orange),
      _StatusFilter(label: 'En Pausa', value: 'pause', color: Colors.purple),
      _StatusFilter(label: 'Completada', value: 'finished', color: Colors.teal),
      _StatusFilter(
          label: 'Fin de Jornada',
          value: 'end_of_day',
          color: Colors.green,
          subKey: 'btn_fin_de_jornada'),
    ];
    return all.where((f) {
      if (f.subKey == null) return true;
      // Ocultar si el backend lo indica O si el tenant está en la lista
      // hardcoded para "Fin de Jornada".
      final hiddenByBackend =
          t.hasToHideComponent('gmao_operations_list', f.subKey!);
      final hiddenByTenant = f.subKey == 'btn_fin_de_jornada' &&
          _isTenantHidden(_hideFinDeJornadaTenants);
      return !hiddenByBackend && !hiddenByTenant;
    }).toList();
  }

  /// Deriva el mapa de colores (nombre → color) desde [_statusFilters].
  Map<String, Color> _statusColors(List<_StatusFilter> filters) =>
      {for (final f in filters) f.label: f.color};

  /// Devuelve el label visible del estado seleccionado (para filtrar offline).
  String? _selectedStatusLabel(List<_StatusFilter> filters) {
    if (_selectedStatusValue == null) return null;
    for (final f in filters) {
      if (f.value == _selectedStatusValue) return f.label;
    }
    return null;
  }

  void _selectStatus(String? value) {
    if (_selectedStatusValue == value) return;
    setState(() {
      _selectedStatusValue = value;
      _statusFilterQuery =
          (value == null || value.isEmpty) ? '' : '&status=$value';
    });
  }

  /// Abre un bottom sheet para escoger el filtro de estado (evita duplicar los
  /// chips con la leyenda de colores del listado).
  void _openStatusFilterSheet(List<_StatusFilter> filters) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .outline
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Filtrar por estado',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatusChip(
                      label: 'Todos',
                      color: Theme.of(context).colorScheme.primary,
                      selected: _selectedStatusValue == null,
                      onTap: () {
                        _selectStatus(null);
                        Navigator.pop(sheetContext);
                      },
                    ),
                    for (final f in filters)
                      _StatusChip(
                        label: f.label,
                        color: f.color,
                        selected: _selectedStatusValue == f.value,
                        onTap: () {
                          _selectStatus(f.value);
                          Navigator.pop(sheetContext);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String get _currentFilterMode => _hasDynTabs
      ? _dynTabs[_selectedTab].key
      : _defaultTabs[_selectedTab].filterMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadConfigs();
      _maybeSyncQueue();
    });
  }

  // ── Config loading ──────────────────────────────────────────────────────────

  Future<void> _loadConfigs() async {
    if (!mounted) return;
    try {
      final client = GetHttpClientCustom();
      final results = await Future.wait<dynamic>([
        client.getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/app-tab-config'),
        client.getDio(
            context: context,
            loader: false,
            urlPath: 'api/v1/gmao/app-card-field-config'),
      ]);

      // Parse tabs
      final tabRaw = results[0];
      final tabList = tabRaw is List
          ? tabRaw
          : (tabRaw is Map && tabRaw['data'] is List
              ? tabRaw['data']
              : <dynamic>[]);
      final enabledTabs = (tabList as List)
          .where((t) => t['enabled'] == true)
          .map((t) =>
              _DynTab(key: t['key'] as String, label: t['label'] as String))
          .toList();

      // Parse card fields
      final fieldRaw = results[1];
      final fieldList = fieldRaw is List
          ? fieldRaw
          : (fieldRaw is Map && fieldRaw['data'] is List
              ? fieldRaw['data']
              : <dynamic>[]);
      final enabledFields = (fieldList as List)
          .where((f) => f['enabled'] == true)
          .map((f) => _CardField(
                key: f['key'] as String,
                label: f['label'] as String,
                sortOrder: (f['sort_order'] as num?)?.toInt() ?? 0,
              ))
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      if (!mounted) return;
      setState(() {
        _dynTabs = enabledTabs;
        _enabledFields = enabledFields;
        _configsLoaded = true;
        if (enabledTabs.isNotEmpty) {
          urlGetDynamic = 'api/v1/gmao/order2/app/tabs';
          moreFiltersDynamic = '&tab=${enabledTabs[0].key}';
          _selectedTab = 0;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _configsLoaded = true);
    }
  }

  // ── Tab selection ───────────────────────────────────────────────────────────

  void _selectTab(int index) {
    if (_selectedTab == index) return;
    setState(() {
      _selectedTab = index;
      if (_hasDynTabs) {
        urlGetDynamic = 'api/v1/gmao/order2/app/tabs';
        moreFiltersDynamic = '&tab=${_dynTabs[index].key}';
      } else {
        urlGetDynamic = _defaultTabs[index].url;
        moreFiltersDynamic = _defaultTabs[index].moreFilters;
      }
    });
  }

  // ── Format element (dynamic or fallback) ────────────────────────────────────

  Map _formatElement(dynamic element) {
    final e = element is Map ? element : <String, dynamic>{};
    final statusValue = e['status'] is Map
        ? (e['status']['name_status']?.toString() ?? '')
        : e['status']?.toString() ?? '';

    // Claves de metadatos: el listado las oculta porque listFlex ignora las
    // que contienen '#'. '#gp_state' solo alimenta el color de la tarjeta;
    // 'gp_id' identifica la orden para la navegación. El estado NO se fija
    // aquí como campo visible: si el back lo habilita, se muestra en su
    // posición de sort_order junto al resto de campos.
    final result = <String, dynamic>{
      'gp_id': e['id'] ?? '',
      '#gp_state': statusValue,
      '#gp_id_assetindividual': e['individual_asset_id'] ?? '',
    };

    if (_enabledFields.isEmpty) {
      // Sin configuración del back: layout por defecto (estado visible).
      result['gp_state'] = statusValue;
      result['Fecha de inicio'] = e['start_date'] ?? '';
      result['MSDRLS07'] = e['individual']?['asset']?['name_asset'] ?? '';
      result['gp_hours_estimated'] = e['estimated_time'] ?? '';
      result['Solicitante'] = e['staff']?['fullname'] ?? '';
      result['gp_priority'] = e['priority'] is Map
          ? (e['priority']['name_priority'] ?? '')
          : e['priority'] ?? '';
      result['MSINPUT05'] = e['description_order'] ?? '';
      result['Tipo de mantenimiento'] =
          e['type']?['name_maintenancetype'] ?? '';
    } else {
      // Con configuración: los campos se muestran en el orden (sort_order)
      // que define el back, incluido 'status' si está habilitado.
      for (final field in _enabledFields) {
        final extractor = _kFieldExtractors[field.key];
        result[field.label] = extractor != null ? extractor(e) : '';
      }
    }
    return result;
  }

  // ── Sync ────────────────────────────────────────────────────────────────────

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
            onPressed: _maybeSyncQueue,
          ),
        );
      },
    );
  }

  Widget _buildTabs() {
    final int tabCount = _hasDynTabs ? _dynTabs.length : _defaultTabs.length;
    if (tabCount <= 1) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          for (int i = 0; i < tabCount; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _TabPill(
                label: _hasDynTabs ? _dynTabs[i].label : _defaultTabs[i].label,
                icon:
                    _hasDynTabs ? Icons.list_alt_rounded : _defaultTabs[i].icon,
                selected: _selectedTab == i,
                onTap: () => _selectTab(i),
              ),
            ),
        ],
      ),
    );
  }

  /// Leyenda de colores táctil (para la vista offline, que no usa
  /// MesDataTablePage). Al pulsarla abre el bottom sheet de filtro.
  Widget _buildColoringLegend(List<_StatusFilter> filters) {
    if (filters.isEmpty) return const SizedBox.shrink();
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _openStatusFilterSheet(filters),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final f in filters)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(width: 10, height: 10, color: f.color),
                  const SizedBox(width: 4),
                  Text(f.label,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            Icon(Icons.filter_list,
                size: 18, color: Theme.of(context).colorScheme.primary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_configsLoaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Selector<ConnectivityProvider, bool>(
      selector: (_, c) => c.isOnline,
      builder: (context, isOnline, _) {
        return Consumer<MesDataTableToolsProvider>(
            builder: (context2, mesDataTableTools, child) {
          return Consumer<TenantClientProvider>(
              builder: (context3, tenantClientProvider, child) {
            return Consumer<GmaoOfflineRepository>(
              builder: (context, repo, __) {
                final statusFilters =
                    _statusFilters(context, tenantClientProvider);
                final statusColors = _statusColors(statusFilters);
                final showStatusFilters =
                    !tenantClientProvider.hasToHideComponent(
                        'gmao_operations_list', 'status_filter');
                if (!isOnline) {
                  return _OfflineOperationsList(
                    format: _formatElement,
                    onTap: (element) async {
                      await RoutesV2().gmaoViewTechnicalTimers(
                          id: element['gp_id'],
                          context: context,
                          idIndividualAsset: element['#gp_id_assetindividual'],
                          enabledFields:
                              _enabledFields.map((f) => f.key).toList());
                      setState(() => reloader = !reloader);
                    },
                    filterMode: _currentFilterMode,
                    repository: repo,
                    statusColors: statusColors,
                    enabledFields: _enabledFields,
                    statusFilterHeader: showStatusFilters
                        ? _buildColoringLegend(statusFilters)
                        : null,
                    selectedStatusLabel: _selectedStatusLabel(statusFilters),
                  );
                }
                return PopScope(
                  child: MesDataTablePage(
                    codeTitle: 'Órdenes pendientes',
                    urlGet: urlGetDynamic,
                    moreFilters: moreFiltersDynamic + _statusFilterQuery,
                    showReloadButton: true,
                    widgetsAppbar: [_buildSyncButton(repo)],
                    simpleFilter: simpleFilter,
                    reload: reloader,
                    longstring: 500,
                    onListLoaded: (list) {
                      repo.saveOrdersListToCache(
                        list.map((e) => Map<String, dynamic>.from(e)).toList(),
                        filterMode: _currentFilterMode,
                      );
                    },
                    coloring:
                        ColorsCards(key: '#gp_state', colors: statusColors),
                    onColoringTap: showStatusFilters
                        ? () => _openStatusFilterSheet(statusFilters)
                        : null,
                    onClick: (element) async {
                      await RoutesV2().gmaoViewTechnicalTimers(
                          id: element['gp_id'],
                          context: context,
                          idIndividualAsset: element['#gp_id_assetindividual'],
                          enabledFields:
                              _enabledFields.map((f) => f.key).toList());
                      setState(() => reloader = !reloader);
                    },
                    listHeadersWidgets: [
                      tenantClientProvider.hasToHideComponent(
                              'gmao_operations_list', 'tab_list')
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: _buildTabs(),
                            ),
                    ],
                    format: _formatElement,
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

// ── Offline list ──────────────────────────────────────────────────────────────

class _OfflineOperationsList extends StatelessWidget {
  const _OfflineOperationsList({
    required this.format,
    required this.onTap,
    required this.filterMode,
    required this.repository,
    required this.statusColors,
    this.enabledFields = const [],
    this.statusFilterHeader,
    this.selectedStatusLabel,
  });

  final Map Function(dynamic) format;
  final void Function(Map) onTap;
  final String filterMode;
  final GmaoOfflineRepository repository;
  final Map<String, Color> statusColors;
  final List<_CardField> enabledFields;

  /// Fila de chips de filtro (mismos que online). null = no mostrar.
  final Widget? statusFilterHeader;

  /// Label del estado seleccionado; si no es null, filtra la lista en cliente.
  final String? selectedStatusLabel;

  String _statusFrom(Map raw, Map formatted) =>
      (raw['status'] is Map
          ? (raw['status'] as Map)['name_status']?.toString()
          : raw['status']?.toString()) ??
      formatted['#gp_state']?.toString() ??
      '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseAppBar(
        titleCode: 'Órdenes pendientes (sin conexión)',
        goBackBool: true,
      ),
      body: Column(
        children: [
          if (statusFilterHeader != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: statusFilterHeader,
            ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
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
                final allCached = snapshot.data ?? [];
                // Filtrado en cliente por estado seleccionado (offline).
                final list = selectedStatusLabel == null
                    ? allCached
                    : allCached
                        .where((raw) =>
                            _statusFrom(raw, format(raw)) ==
                            selectedStatusLabel)
                        .toList();
                if (list.isEmpty) {
                  return Center(
                    child: Text(
                      selectedStatusLabel != null
                          ? 'No hay órdenes en caché para el estado "$selectedStatusLabel".'
                          : 'No hay órdenes en caché. Conecta a internet y abre esta pantalla para descargarlas.',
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
                    final orderId = raw['id']?.toString() ??
                        formatted['gp_id']?.toString() ??
                        '';
                    final status = _statusFrom(raw, formatted);
                    final cardColor = statusColors[status] ??
                        Theme.of(context).colorScheme.surface;

                    final String titleText;
                    final String subtitleText;

                    if (enabledFields.isEmpty) {
                      // Fallback to default layout
                      final location = formatted['MSDRLS07']?.toString() ??
                          raw['individual']?['asset']?['name_asset']
                              ?.toString() ??
                          '';
                      titleText = formatted['MSINPUT05']?.toString() ?? 'Orden';
                      subtitleText = orderId.isNotEmpty
                          ? 'ID $orderId · $status · $location'
                          : '$status · $location';
                    } else {
                      // Dynamic layout: build rows from enabled fields in sort_order
                      final rows = enabledFields
                          .map((f) {
                            final extractor = _kFieldExtractors[f.key];
                            final value =
                                extractor != null ? extractor(raw) : '';
                            return value.isNotEmpty
                                ? '${f.label}: $value'
                                : null;
                          })
                          .whereType<String>()
                          .toList();
                      titleText = rows.isNotEmpty
                          ? rows.first
                          : (orderId.isNotEmpty ? 'OT $orderId' : 'Orden');
                      subtitleText =
                          rows.length > 1 ? rows.skip(1).join('\n') : status;
                    }

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 0,
                      surfaceTintColor: Colors.transparent,
                      color: cardColor,
                      child: ListTile(
                        title: Text(titleText,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(subtitleText,
                            maxLines: 3, overflow: TextOverflow.ellipsis),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => onTap(formatted),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Fallback tab model ────────────────────────────────────────────────────────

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
  final String moreFilters;
  final String filterMode;
}

// ── Tab pill widget ───────────────────────────────────────────────────────────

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

// ── Status filter chip widget ─────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;

  /// Color de acento del estado (se usa como fondo al seleccionar y como punto).
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color fg = selected ? Colors.white : scheme.onSurfaceVariant;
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
                ? color
                : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: selected ? color : scheme.outlineVariant,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : color,
                  shape: BoxShape.circle,
                ),
              ),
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
