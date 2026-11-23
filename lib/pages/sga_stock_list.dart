import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_kit_assemble_sheet.dart';
import 'package:flutter_application_1/components/sga_return_consumption_sheet.dart';
import 'package:flutter_application_1/components/sga_stock_transfer_sheet.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/pages/sga_kit_stock_tab.dart';
import 'package:flutter_application_1/pages/sga_stock_list_logic.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaStockList extends StatefulWidget {
  const SgaStockList({super.key});

  @override
  State<SgaStockList> createState() => _SgaStockListState();
}

class _SgaStockListState extends State<SgaStockList>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _kitsReload = false;
  bool _loadingKits = false;
  final GlobalKey<_ArticulosTabState> _articulosKey =
      GlobalKey<_ArticulosTabState>();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openAssembleFlow() async {
    setState(() => _loadingKits = true);
    List<dynamic> kits = [];
    try {
      final resp = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/kits/list?paginate=9999',
        loader: false,
      );
      final data = resp['data'];
      kits = data is List
          ? data
          : (data is Map && data['data'] is List ? data['data'] : []);
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
      return;
    } finally {
      if (mounted) setState(() => _loadingKits = false);
    }

    if (!mounted) return;

    final Map? selectedKit = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _KitPickerSheet(kits: kits),
    );
    if (selectedKit == null || !mounted) return;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SgaKitAssembleSheet(kit: selectedKit),
    );
    if (result == true && mounted) {
      setState(() => _kitsReload = !_kitsReload);
    }
  }

  Future<void> _openReturnConsumptionFlow() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SgaReturnConsumptionSheet(),
    );
    if (result == true && mounted) {
      _articulosKey.currentState?._triggerReload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final surface = Theme.of(context).colorScheme.surface;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: primary,
        title: Text(
          'Stock',
          style: TextStyle(
              color: surface, fontSize: 16, fontWeight: FontWeight.w600),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: surface),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_tabController.index == 0)
            IconButton(
              icon: Icon(Icons.assignment_return_outlined, color: surface),
              tooltip: 'Devolver consumo',
              onPressed: _openReturnConsumptionFlow,
            ),
          if (_tabController.index == 1)
            _loadingKits
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: surface, strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    icon: Icon(Icons.add_box_outlined, color: surface),
                    tooltip: 'Ensamblar kit',
                    onPressed: _openAssembleFlow,
                  ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: surface,
          unselectedLabelColor: surface.withOpacity(0.55),
          indicatorColor: surface,
          tabs: const [
            Tab(text: 'Artículos'),
            Tab(text: 'Kits'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _ArticulosTab(key: _articulosKey),
          SgaKitStockTab(reload: _kitsReload),
        ],
      ),
    );
  }
}

// ── Tab Artículos ────────────────────────────────────────────────────────────

class _ArticulosTab extends StatefulWidget {
  const _ArticulosTab({super.key});

  @override
  State<_ArticulosTab> createState() => _ArticulosTabState();
}

class _ArticulosTabState extends State<_ArticulosTab> {
  bool _reload = false;

  void _triggerReload() => setState(() => _reload = !_reload);

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Stock',
      urlGet: 'api/v1/sga/location/slots/stock/list',
      suggestionsUrl: 'api/v1/sga/location/slots/stock/suggestions',
      moreFilters:
          '&include_quarantine=true&include_returns=true&slotlocked=true',
      reload: _reload,
      baseApp: true,
      longstring: 50,
      onClick: (element) async {},
      format: (element) {
        final Map raw = element is Map ? element : {};
        final warehouseId = (raw['slot'] as Map?)?['warehouse_id'];
        final originSlotId = raw['slot_id'];
        final articleId = raw['article_id'];
        final availableQty = (raw['quantity'] as num?) ?? 0;
        final articleName =
            (raw['article'] as Map?)?['short_desc']?.toString() ?? '—';
        final slotCode = (raw['slot'] as Map?)?['code']?.toString() ?? '—';

        final formatted = SgaStockListLogic.formatElement(
            raw is Map<String, dynamic> ? raw : Map<String, dynamic>.from(raw));

        if (formatted['#all']['slot']['is_locked'] == true) {
          return formatted;
        }

        if (formatted['#all']['slot']['dependency_id'] == 6) {
          return formatted;
        }

        if (formatted['#all']['slot']['dependency_id'] == 5) {
          formatted['Acciones'] = Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                if (warehouseId == null ||
                    originSlotId == null ||
                    articleId == null) {
                  return;
                }
                final result = await showModalBottomSheet<bool>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => SgaStockTransferSheet(
                    warehouseId: warehouseId,
                    originSlotId: originSlotId,
                    articleId: articleId,
                    availableQty: availableQty,
                    articleName: articleName,
                    fetchingSlots:
                        'api/v1/sga/location/slots/free?paginate=15&warehouse_id=$warehouseId',
                    slotCode: slotCode,
                  ),
                );
                if (result == true && mounted) {
                  setState(() => _reload = !_reload);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.onPrimary,
                foregroundColor: Theme.of(ctx).colorScheme.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                textStyle: const TextStyle(fontSize: 12),
              ),
              child: const Text('Reincomporación a stock'),
            ),
          );
          return formatted;
        } else {
          formatted['Acciones'] = Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                if (warehouseId == null ||
                    originSlotId == null ||
                    articleId == null) {
                  return;
                }
                final result = await showModalBottomSheet<bool>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => SgaStockTransferSheet(
                    warehouseId: warehouseId,
                    originSlotId: originSlotId,
                    articleId: articleId,
                    availableQty: availableQty,
                    fetchingSlots:
                        'api/v1/sga/location/slots/dependency/return/paginated?paginate=15&warehouse_id=$warehouseId',
                    articleName: articleName,
                    slotCode: slotCode,
                  ),
                );
                if (result == true && mounted) {
                  setState(() => _reload = !_reload);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.onPrimary,
                foregroundColor: Theme.of(ctx).colorScheme.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                textStyle: const TextStyle(fontSize: 12),
              ),
              child: const Text('Reenvío a proveedores'),
            ),
          );
          return formatted;
        }
      },
    );
  }
}

// ── Kit picker (inline, for ensamblar flow) ──────────────────────────────────

class _KitPickerSheet extends StatefulWidget {
  final List<dynamic> kits;

  const _KitPickerSheet({required this.kits});

  @override
  State<_KitPickerSheet> createState() => _KitPickerSheetState();
}

class _KitPickerSheetState extends State<_KitPickerSheet> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.kits.where((k) {
      final kit = k as Map;
      final name = kit['name']?.toString().toLowerCase() ?? '';
      final sku = kit['sku_code']?.toString().toLowerCase() ?? '';
      return name.contains(_search) || sku.contains(_search);
    }).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Seleccionar kit',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o SKU',
                prefixIcon: const Icon(Icons.search, size: 20),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _search = v.toLowerCase()),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.45),
              child: filtered.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text('Sin resultados',
                            style: TextStyle(color: Colors.grey)),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (ctx, i) {
                        final kit = filtered[i] as Map;
                        return ListTile(
                          title: Text(kit['name']?.toString() ?? '—'),
                          subtitle: Text(kit['sku_code']?.toString() ?? ''),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () => Navigator.of(context).pop(kit),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
