import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
import 'package:flutter_application_1/components/sga_inventory/add_unexpected_item_dialog.dart';
import 'package:flutter_application_1/components/sga_inventory/kit_count.dart';
import 'package:flutter_application_1/components/sga_inventory/slot_search_picker.dart';
import 'package:flutter_application_1/components/sga_inventory/articles_first_layout.dart';
import 'package:flutter_application_1/components/sga_inventory/pairs_layout.dart';
import 'package:flutter_application_1/components/sga_inventory/slots_first_layout.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';
import 'package:provider/provider.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';

class SgaInventoryWorkOrder extends StatefulWidget {
  final int taskId;
  const SgaInventoryWorkOrder({super.key, required this.taskId});

  @override
  State<SgaInventoryWorkOrder> createState() => _SgaInventoryWorkOrderState();
}

class _SgaInventoryWorkOrderState extends State<SgaInventoryWorkOrder> {
  bool _loading = true;
  String? _error;
  WorkOrderResponse? _response;
  bool _submitting = false;
  bool _pausing = false;
  // Permite que el PopScope deje salir una vez hemos hecho flush de lo pendiente.
  bool _canPop = false;
  InventoryEntriesController? _controller;
  final ValueNotifier<int?> _highlightSlotId = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _controller =
          InventoryEntriesController(taskId: widget.taskId, context: context);
      await _start();
      await _loadWorkOrder();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    _highlightSlotId.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/inventory-tasks/${widget.taskId}/start',
        jsonData: {},
        loader: false,
      );
    } on DioException catch (_) {
      // Idempotent — already in_progress returns 200; completed/cancelled
      // returns 422 which we surface through the subsequent work-order load.
    } catch (_) {}
  }

  Future<void> _loadWorkOrder() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/inventory-tasks/${widget.taskId}/work-order',
        loader: false,
      );

      final data = (res is Map && res['data'] is Map)
          ? Map<String, dynamic>.from(res['data'] as Map)
          : <String, dynamic>{};

      if (data['task'] == null) {
        if (!mounted) return;
        setState(() {
          _error = 'No se pudo cargar la orden de trabajo.';
          _loading = false;
        });
        return;
      }

      final response = WorkOrderResponse.fromJson(data);
      if (!mounted) return;
      _controller!.updateContext(context);
      _controller!.hydrateFromResponse(response);
      KitInfoCache.addFromResponse(response);

      setState(() {
        _response = response;
        _loading = false;
      });

      // Nombres de kits contados como inesperados en otra sesión.
      if (response.task.includesKits) {
        KitInfoCache.ensureFor(context, response).then((found) {
          if (found && mounted) setState(() {});
        }).catchError((_) {});
      }
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(e)?.toString() ?? 'Error de red';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _submitAll() async {
    if (_controller == null) return;
    setState(() => _submitting = true);
    try {
      // Drain any pending debounce + in-flight POST /results so the server has
      // every reported entry before we mark the operator as done.
      await _controller!.flushPending();
      if (!mounted) return;

      final response = await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/inventory-tasks/${widget.taskId}/submit',
        jsonData: {'counts': []},
        loader: true,
      );

      if (!mounted) return;

      final raw = response?.data;
      final parsed = raw is String ? jsonDecode(raw) : raw;
      final responseData =
          Map<String, dynamic>.from((parsed?['data'] as Map?) ?? {});

      if (!mounted) return;
      await RoutesV2().sgaInventorySubmitResult(
        context: context,
        taskId: widget.taskId,
        submitResponse: responseData,
      );
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)?.toString() ?? 'Error de red'));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError(e.toString()));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Pausa la tarea: guarda lo pendiente y pide al backend cambiar el estado a
  /// `paused` (no es terminal — se puede reanudar reabriendo la tarea). Los
  /// conteos ya están persistidos vía POST /results; el body va vacío.
  Future<void> _pause() async {
    if (_controller == null) return;
    setState(() => _pausing = true);
    try {
      await _controller!.flushPending();
      if (!mounted) return;

      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/inventory-tasks/${widget.taskId}/pause',
        jsonData: {},
        loader: true,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
          'Tarea pausada. Puedes continuar más tarde.'));
      _canPop = true;
      Navigator.pop(context, true);
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)?.toString() ?? 'Error de red'));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError(e.toString()));
    } finally {
      if (mounted) setState(() => _pausing = false);
    }
  }

  Future<void> _openInventoryQrScanner() async {
    if (_response == null) return;

    final scanned = await showDialog<String>(
      context: context,
      builder: (_) => const _InventoryQrScanDialog(),
    );
    if (scanned == null || scanned.trim().isEmpty || !mounted) return;

    // Parse: try JSON {code/slot_code}, fallback to raw string
    String code = scanned.trim();
    try {
      final decoded = jsonDecode(code);
      if (decoded is Map) {
        code = decoded['code']?.toString() ??
            decoded['slot_code']?.toString() ??
            code;
      }
    } catch (_) {}

    final task = _response!.task;
    final slots = _response!.slots;

    final WorkOrderSlot? match = slots.cast<WorkOrderSlot?>().firstWhere(
          (s) => s!.code.toLowerCase() == code.toLowerCase(),
          orElse: () => null,
        );

    // ── All-warehouse tasks ────────────────────────────────────────────────
    // Scanning a location always opens the add dialog with that slot
    // preselected. In slots_first (all+all) there are 10k+ slots so scrolling
    // to a card is impractical; in articles_first (all+specific) no slots are
    // preloaded at all. Either way, the operator registers what they found at
    // the scanned location.
    if (task.slotScope == 'all') {
      if (match != null) {
        await _openAddDialogForSlot(SlotSearchResult(
          id: match.id,
          code: match.code,
          denominacion: match.denominacion,
          dependency: match.dependency,
        ));
      } else {
        // Not in the (possibly empty) preloaded list — resolve via API.
        await _openUnexpectedDialogByQrCode(code);
      }
      return;
    }

    // ── Specific-slot tasks ────────────────────────────────────────────────
    // The scanned slot must belong to the task's assigned slots.
    if (match == null) {
      if (!mounted) return;
      _showInvalidSlotDialog(code);
      return;
    }

    // Solo kits: no hay tarjetas de slot, se registra el kit en el hueco.
    if (task.itemScope == 'kits') {
      await _openAddDialogForSlot(SlotSearchResult(
        id: match.id,
        code: match.code,
        denominacion: match.denominacion,
        dependency: match.dependency,
      ));
      return;
    }

    // Slot found in the assigned list → expand its card.
    _highlightSlotId.value = match.id;
    // Reset so the same slot can be re-scanned.
    Future.delayed(
        const Duration(seconds: 2), () => _highlightSlotId.value = null);
  }

  void _showInvalidSlotDialog(String code) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(children: [
          Icon(Icons.warning_amber_rounded,
              color: Colors.orange.shade700, size: 22),
          const SizedBox(width: 8),
          const Expanded(
              child:
                  Text('Ubicación no válida', style: TextStyle(fontSize: 16))),
        ]),
        content: Text(
          'La ubicación "$code" no pertenece a esta tarea de inventario.\n\nSólo puedes registrar en las ubicaciones asignadas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  /// Abre un diálogo con [SlotSearchPicker] para buscar una ubicación por
  /// código o denominación (alternativa al escaneo de QR).
  Future<void> _openSlotSearchDialog() async {
    if (_response == null) return;
    final result = await showDialog<SlotSearchResult>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Buscar ubicación', style: TextStyle(fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: SlotSearchPicker(
            taskId: widget.taskId,
            onSelected: (r) => Navigator.of(ctx).pop(r),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    await _handleSlotSearchSelected(result);
  }

  /// Igual que [_openInventoryQrScanner] pero con un slot ya resuelto (sin
  /// necesidad de escanear ni de golpear `searchable-slots` de nuevo, ya que
  /// [SlotSearchPicker] ya devuelve el [SlotSearchResult] completo).
  Future<void> _handleSlotSearchSelected(SlotSearchResult found) async {
    final task = _response!.task;
    final slots = _response!.slots;

    if (task.slotScope == 'all') {
      await _openAddDialogForSlot(found);
      return;
    }

    final WorkOrderSlot? match = slots.cast<WorkOrderSlot?>().firstWhere(
          (s) => s!.id == found.id,
          orElse: () => null,
        );

    if (match == null) {
      if (!mounted) return;
      _showInvalidSlotDialog(found.code);
      return;
    }

    if (task.itemScope == 'kits') {
      await _openAddDialogForSlot(found);
      return;
    }

    _highlightSlotId.value = match.id;
    Future.delayed(
        const Duration(seconds: 2), () => _highlightSlotId.value = null);
  }

  /// Opens [AddUnexpectedItemDialog] with [slot] preselected. Con kits en
  /// la tarea, abre el alta de kit (solo kits) o pregunta qué se ha
  /// encontrado (artículos y kits).
  Future<void> _openAddDialogForSlot(SlotSearchResult slot) async {
    if (_controller == null || _response == null) return;
    final kind = await _chooseFoundKind();
    if (kind == null || !mounted) return;
    if (kind == 'kit') {
      await AddUnexpectedKitDialog.show(
        context,
        response: _response!,
        controller: _controller!,
        preselectedSlot: slot,
      );
      return;
    }
    await AddUnexpectedItemDialog.show(
      context,
      taskId: widget.taskId,
      controller: _controller!,
      preselectedSlot: slot,
    );
  }

  /// 'article' | 'kit' según el alcance de la tarea; con ambos, pregunta.
  Future<String?> _chooseFoundKind() async {
    final task = _response?.task;
    if (task == null || !task.includesKits) return 'article';
    if (!task.includesArticles) return 'kit';
    return showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('¿Qué has encontrado?',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Artículo'),
              onTap: () => Navigator.pop(ctx, 'article'),
            ),
            ListTile(
              leading: const Icon(Icons.all_inbox_outlined),
              title: const Text('Kit'),
              onTap: () => Navigator.pop(ctx, 'kit'),
            ),
          ],
        ),
      ),
    );
  }

  /// Resolves [code] via the searchable-slots API and opens
  /// [AddUnexpectedItemDialog] with the slot preselected. Used for all-warehouse
  /// tasks where the slot is not in the preloaded list.
  Future<void> _openUnexpectedDialogByQrCode(String code) async {
    if (_controller == null || _response == null) return;
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/inventory-tasks/${widget.taskId}/searchable-slots?q=${Uri.encodeQueryComponent(code)}',
        loader: false,
      );
      final dataRaw =
          (res is Map && res['data'] is List) ? res['data'] as List : [];
      final results = dataRaw
          .map((e) =>
              SlotSearchResult.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      // Prefer an exact code match; fall back to the only result if the search
      // returned exactly one candidate (handles minor formatting differences).
      SlotSearchResult? found = results.cast<SlotSearchResult?>().firstWhere(
            (s) => s!.code.toLowerCase() == code.toLowerCase(),
            orElse: () => null,
          );
      found ??= results.length == 1 ? results.first : null;

      if (!mounted) return;

      if (found == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Slot "$code" no encontrado en el almacén')),
        );
        return;
      }

      await _openAddDialogForSlot(found);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al buscar la ubicación')),
        );
      }
    }
  }

  Future<void> _openUnexpectedDialog() async {
    if (_controller == null || _response == null) return;
    final kind = await _chooseFoundKind();
    if (kind == null || !mounted) return;
    if (kind == 'kit') {
      await AddUnexpectedKitDialog.show(
        context,
        response: _response!,
        controller: _controller!,
      );
      return;
    }
    await AddUnexpectedItemDialog.show(
      context,
      taskId: widget.taskId,
      controller: _controller!,
    );
  }

  Widget _buildBody() {
    final response = _response!;
    final task = response.task;

    // TOBALINA-1037: tarea solo de kits → lista de kits por hueco.
    if (task.itemScope == 'kits') {
      return Column(
        children: [
          _TaskSummaryBanner(task: task),
          Expanded(
            child: InventoryKitsPanel(
              response: response,
              controller: _controller!,
              readOnly: task.isSubmitted,
            ),
          ),
        ],
      );
    }

    final Widget layoutBody;
    switch (response.layout) {
      case WorkOrderLayout.slotsFirst:
        layoutBody = SlotsFirstLayout(
          response: response,
          controller: _controller!,
          highlightSlotId: _highlightSlotId,
        );
        break;
      case WorkOrderLayout.articlesFirst:
        layoutBody =
            ArticlesFirstLayout(response: response, controller: _controller!);
        break;
      case WorkOrderLayout.pairs:
        layoutBody = PairsLayout(response: response, controller: _controller!);
        break;
    }
    // Artículos y kits: los kits van en la tarjeta de su slot (layout por
    // slots); los que no tienen tarjeta, en un panel plegable encima.
    final kitSlotsInCards = response.layout == WorkOrderLayout.slotsFirst
        ? response.slots.map((s) => s.id).toSet()
        : <int>{};
    final showKitsPanel = task.includesKits &&
        InventoryKitsPanel.hasContent(
            response, _controller!, kitSlotsInCards);

    return Column(
      children: [
        _TaskSummaryBanner(task: response.task),
        if (showKitsPanel)
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: ExpansionTile(
              leading: const Icon(Icons.all_inbox_outlined),
              title: const Text('Kits',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              initiallyExpanded: response.layout != WorkOrderLayout.slotsFirst,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.4),
                  child: InventoryKitsPanel(
                    response: response,
                    controller: _controller!,
                    readOnly: task.isSubmitted,
                    excludeSlotIds: kitSlotsInCards,
                    shrinkWrap: true,
                  ),
                ),
              ],
            ),
          ),
        Expanded(child: layoutBody),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_controller != null) _controller!.updateContext(context);

    final task = _response?.task;
    final isReadOnly = task?.isSubmitted ?? false;
    final isOnline = context.watch<ConnectivityProvider>().isOnline;

    final showQrButton = !_loading &&
        _error == null &&
        _response != null &&
        !isReadOnly &&
        isOnline;

    return PopScope(
      // Al salir por atrás/sistema no perdemos lo tecleado: drenamos el debounce
      // (dispose() lo cancelaría sin dispararlo). Salir por atrás NO pausa la
      // tarea (sigue in_progress); pausar es una acción explícita del botón.
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        await _controller?.flushPending();
        if (!mounted) return;
        setState(() => _canPop = true);
        navigator.pop(result);
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        appBar: BaseAppBar(
          titleCode: 'Orden de trabajo',
          goBackBool: true,
          widgets: showQrButton
              ? [
                  IconButton(
                    icon: const Icon(Icons.search, color: Colors.white),
                    tooltip: 'Buscar ubicación',
                    onPressed: _openSlotSearchDialog,
                  ),
                  IconButton(
                    icon:
                        const Icon(Icons.qr_code_scanner, color: Colors.white),
                    tooltip: 'Escanear ubicación',
                    onPressed: _openInventoryQrScanner,
                  ),
                ]
              : null,
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                  )
                : _response == null
                    ? const Center(child: Text('Sin datos.'))
                    : ChangeNotifierProvider<InventoryEntriesController>.value(
                        value: _controller!,
                        child: Consumer<InventoryEntriesController>(
                          builder: (context, _, __) => _buildBody(),
                        ),
                      ),
        floatingActionButton:
            (_loading || _error != null || _response == null || isReadOnly)
                ? null
                : Tooltip(
                    message: isOnline
                        ? ''
                        : 'Sin conexión — restaura la red para añadir hallazgos',
                    child: FloatingActionButton.extended(
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: Text(task?.itemScope == 'kits'
                          ? 'Añadir kit encontrado'
                          : (task?.includesKits ?? false)
                              ? 'Añadir encontrado'
                              : 'Añadir artículo encontrado'),
                      onPressed: isOnline ? _openUnexpectedDialog : null,
                      backgroundColor: isOnline
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).disabledColor,
                    ),
                  ),
        bottomNavigationBar: (_loading || _error != null || _response == null)
            ? null
            : isReadOnly
                ? SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Ya enviaste tus conteos para esta tarea.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.outline,
                            fontSize: 12),
                      ),
                    ),
                  )
                : SafeArea(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        border: Border(
                          top: BorderSide(
                            color: Theme.of(context)
                                .colorScheme
                                .outline
                                .withValues(alpha: 0.18),
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          // Pausar: guarda lo pendiente y deja la tarea en `paused`
                          // (no terminal). Deshabilitado sin conexión.
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: (_submitting || _pausing || !isOnline)
                                  ? null
                                  : _pause,
                              icon: _pausing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.pause_rounded),
                              label: Text(
                                _pausing ? 'Pausando…' : 'Pausar',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    Theme.of(context).colorScheme.primary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed:
                                  (_submitting || _pausing) ? null : _submitAll,
                              icon: _submitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.send_rounded),
                              label: Text(
                                _submitting
                                    ? 'Enviando…'
                                    : 'Enviar mis conteos',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    Theme.of(context).colorScheme.primary,
                                foregroundColor:
                                    Theme.of(context).colorScheme.onPrimary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}

class _InventoryQrScanDialog extends StatefulWidget {
  const _InventoryQrScanDialog();

  @override
  State<_InventoryQrScanDialog> createState() => _InventoryQrScanDialogState();
}

class _InventoryQrScanDialogState extends State<_InventoryQrScanDialog> {
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'inventoryQR');
  QRViewController? _ctrl;
  bool _scanned = false;

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  void _onCreated(QRViewController ctrl) {
    _ctrl = ctrl;
    ctrl.scannedDataStream.listen((data) {
      if (_scanned || data.code == null || data.code!.trim().isEmpty) return;
      _scanned = true;
      _ctrl?.pauseCamera();
      Navigator.of(context).pop(data.code!.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Escanear ubicación',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 260,
                child: QRView(
                  key: _qrKey,
                  onQRViewCreated: _onCreated,
                  onPermissionSet: (ctrl, granted) {
                    if (!granted && mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Permiso de cámara denegado')),
                      );
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Apunta la cámara al código QR de la ubicación',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _TaskSummaryBanner extends StatelessWidget {
  final WorkOrderTask task;
  const _TaskSummaryBanner({required this.task});

  String _layoutLabel() {
    if (task.itemScope == 'kits') return 'Kits';
    if (task.slotScope == 'specific' &&
        task.articleScope == 'specific' &&
        task.mode == 'blind') {
      return 'Slot + Artículo (libre)';
    }
    if (task.articleScope == 'specific') return 'Por artículo';
    return 'Por slot';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final modeColor = task.isBlind ? Colors.deepOrange : cs.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          bottom: BorderSide(color: cs.outline.withValues(alpha: 0.18)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: modeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              task.isBlind
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: modeColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      task.isBlind ? 'CIEGO' : 'INFORMADO',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w700,
                        color: modeColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _layoutLabel(),
                        style: TextStyle(
                          fontSize: 10,
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  task.warehouseName.isEmpty
                      ? 'Almacén #${task.warehouseId}'
                      : task.warehouseName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (task.isSubmitted)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.green.shade300),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline,
                      size: 12, color: Colors.green.shade700),
                  const SizedBox(width: 4),
                  Text(
                    'Enviado',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.green.shade700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
