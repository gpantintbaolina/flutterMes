import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
import 'package:flutter_application_1/components/sga_inventory/add_unexpected_item_dialog.dart';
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
  InventoryEntriesController? _controller;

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

      setState(() {
        _response = response;
        _loading = false;
      });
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

  Future<void> _openUnexpectedDialog() async {
    if (_controller == null || _response == null) return;
    await AddUnexpectedItemDialog.show(
      context,
      taskId: widget.taskId,
      controller: _controller!,
    );
  }

  Widget _buildBody() {
    final response = _response!;
    final Widget layoutBody;
    switch (response.layout) {
      case WorkOrderLayout.slotsFirst:
        layoutBody =
            SlotsFirstLayout(response: response, controller: _controller!);
        break;
      case WorkOrderLayout.articlesFirst:
        layoutBody =
            ArticlesFirstLayout(response: response, controller: _controller!);
        break;
      case WorkOrderLayout.pairs:
        layoutBody = PairsLayout(response: response, controller: _controller!);
        break;
    }
    return Column(
      children: [
        _TaskSummaryBanner(task: response.task),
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

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      appBar: const BaseAppBar(
        titleCode: 'Orden de trabajo',
        goBackBool: true,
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
                    label: const Text('Añadir artículo encontrado'),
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
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _submitting ? null : _submitAll,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.send_rounded),
                        label: Text(
                          _submitting ? 'Enviando…' : 'Enviar mis conteos',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          foregroundColor:
                              Theme.of(context).colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _TaskSummaryBanner extends StatelessWidget {
  final WorkOrderTask task;
  const _TaskSummaryBanner({required this.task});

  String _layoutLabel() {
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
