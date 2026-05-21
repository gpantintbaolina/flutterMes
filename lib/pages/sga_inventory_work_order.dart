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
    switch (response.layout) {
      case WorkOrderLayout.slotsFirst:
        return SlotsFirstLayout(
            response: response, controller: _controller!);
      case WorkOrderLayout.articlesFirst:
        return ArticlesFirstLayout(
            response: response, controller: _controller!);
      case WorkOrderLayout.pairs:
        return PairsLayout(response: response, controller: _controller!);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_controller != null) _controller!.updateContext(context);

    final task = _response?.task;
    final isReadOnly = task?.isSubmitted ?? false;
    final isOnline = context.watch<ConnectivityProvider>().isOnline;

    return Scaffold(
      appBar: BaseAppBar(
        titleCode: 'Orden de trabajo',
        goBackBool: true,
        widgets: task != null
            ? [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Chip(
                    label: Text(
                      task.isBlind ? 'Ciego' : 'Informado',
                      style: const TextStyle(fontSize: 11),
                    ),
                    padding: EdgeInsets.zero,
                  ),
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
      floatingActionButton: (_loading ||
              _error != null ||
              _response == null ||
              isReadOnly)
          ? null
          : Tooltip(
              message:
                  isOnline ? '' : 'Sin conexión — restaura la red para añadir hallazgos',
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
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _submitting ? null : _submitAll,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.send),
                        label: const Text('Enviar conteos'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          foregroundColor:
                              Theme.of(context).colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}
