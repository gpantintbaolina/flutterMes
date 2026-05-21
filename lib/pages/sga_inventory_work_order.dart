import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaInventoryWorkOrder extends StatefulWidget {
  final int taskId;
  const SgaInventoryWorkOrder({super.key, required this.taskId});

  @override
  State<SgaInventoryWorkOrder> createState() => _SgaInventoryWorkOrderState();
}

class _CountEntry {
  final WorkOrderItem item;
  bool included;
  final TextEditingController quantityController;
  final TextEditingController notesController;
  bool showNotes;

  _CountEntry({
    required this.item,
    required this.quantityController,
    required this.notesController,
  })  : included = true,
        showNotes = false;
}

class _ListRow {
  final bool isHeader;
  // header fields
  final int? slotId;
  final String? slotCode;
  final String? slotDenominacion;
  final String? dependency;
  // item field
  final int? entryIndex;

  _ListRow.header({
    required this.slotId,
    required this.slotCode,
    this.slotDenominacion,
    this.dependency,
  })  : isHeader = true,
        entryIndex = null;

  _ListRow.item({required this.entryIndex})
      : isHeader = false,
        slotId = null,
        slotCode = null,
        slotDenominacion = null,
        dependency = null;
}

class _SgaInventoryWorkOrderState extends State<SgaInventoryWorkOrder> {
  bool _loading = true;
  String? _error;
  WorkOrderTask? _task;
  final List<_CountEntry> _entries = [];
  final List<_ListRow> _displayRows = [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _start();
      await _loadWorkOrder();
    });
  }

  @override
  void dispose() {
    for (final e in _entries) {
      e.quantityController.dispose();
      e.notesController.dispose();
    }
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
      // Idempotent — ignore errors (already in_progress returns 200; completed/cancelled returns 422 which we handle via work-order load)
    } catch (_) {}
  }

  Future<void> _loadWorkOrder() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/inventory-tasks/${widget.taskId}/work-order',
        loader: false,
      );

      final data = (res is Map && res['data'] is Map) ? res['data'] as Map : {};
      final taskJson = data['task'] as Map?;
      final itemsJson = data['items'] as List? ?? [];

      if (taskJson == null) {
        if (!mounted) return;
        setState(() {
          _error = 'No se pudo cargar la orden de trabajo.';
          _loading = false;
        });
        return;
      }

      final task = WorkOrderTask.fromJson(Map<String, dynamic>.from(taskJson));
      final items = itemsJson
          .map((e) => WorkOrderItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      final entries = items.map((item) {
        final initText = item.currentQuantity != null
            ? _formatQty(item.currentQuantity!)
            : '';
        return _CountEntry(
          item: item,
          quantityController: TextEditingController(text: initText),
          notesController: TextEditingController(),
        );
      }).toList();

      // Build flat display list grouped by slot
      final seenSlots = <int>{};
      final rows = <_ListRow>[];
      for (int i = 0; i < entries.length; i++) {
        final slotId = entries[i].item.slotId;
        if (!seenSlots.contains(slotId)) {
          seenSlots.add(slotId);
          rows.add(_ListRow.header(
            slotId: slotId,
            slotCode: entries[i].item.slotCode,
            slotDenominacion: entries[i].item.slotDenominacion,
            dependency: entries[i].item.dependency,
          ));
        }
        rows.add(_ListRow.item(entryIndex: i));
      }

      if (!mounted) return;
      setState(() {
        _task = task;
        _entries.addAll(entries);
        _displayRows.addAll(rows);
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(e);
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

  String _formatQty(double qty) {
    return qty == qty.truncateToDouble() ? qty.toInt().toString() : qty.toString();
  }

  Future<void> _submitAll() async {
    for (int i = 0; i < _entries.length; i++) {
      final entry = _entries[i];
      if (!entry.included) continue;
      final text = entry.quantityController.text.trim();
      if (text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(
              'Ingresa la cantidad para "${entry.item.skuCode}" o marca "No cuento este ítem".'),
        );
        return;
      }
      final qty = double.tryParse(text);
      if (qty == null || qty < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(
              'Cantidad inválida para "${entry.item.skuCode}". Debe ser un número >= 0.'),
        );
        return;
      }
    }

    final counts = <Map<String, dynamic>>[];
    for (final entry in _entries) {
      if (!entry.included) continue;
      final qty = double.parse(entry.quantityController.text.trim());
      final count = <String, dynamic>{
        'slot_id': entry.item.slotId,
        'article_id': entry.item.articleId,
        'quantity': qty,
      };
      final notes = entry.notesController.text.trim();
      if (notes.isNotEmpty) count['notes'] = notes;
      counts.add(count);
    }

    setState(() => _submitting = true);
    try {
      final response = await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/inventory-tasks/${widget.taskId}/submit',
        jsonData: {'counts': counts},
        loader: true,
      );

      if (!mounted) return;

      final body = jsonDecode(response?.data as String? ?? '{}');
      final responseData =
          Map<String, dynamic>.from((body['data'] as Map?) ?? {});

      await RoutesV2().sgaInventorySubmitResult(
        context: context,
        taskId: widget.taskId,
        submitResponse: responseData,
      );
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError(errorMessage(e)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError(e.toString()));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _buildSlotHeader(_ListRow row) {
    return Container(
      color: Theme.of(context).colorScheme.primaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.location_on_outlined,
              size: 16,
              color: Theme.of(context).colorScheme.onPrimaryContainer),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              [
                row.slotCode ?? '',
                if (row.slotDenominacion != null &&
                    row.slotDenominacion!.isNotEmpty)
                  row.slotDenominacion!,
                if (row.dependency != null && row.dependency!.isNotEmpty)
                  row.dependency!,
              ].join(' · '),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemRow(int index) {
    final entry = _entries[index];
    final item = entry.item;
    final isBlind = _task?.mode == 'blind';

    return StatefulBuilder(
      builder: (context, setRowState) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.skuCode,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13)),
                        Text(item.shortDesc,
                            style: const TextStyle(fontSize: 12),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        if (!isBlind && item.currentQuantity != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Stock actual: ${_formatQty(item.currentQuantity!)}',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).colorScheme.outline),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (entry.included)
                    SizedBox(
                      width: 90,
                      child: TextFormField(
                        controller: entry.quantityController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true, signed: false),
                        decoration: const InputDecoration(
                          labelText: 'Cantidad',
                          isDense: true,
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  TextButton.icon(
                    icon: Icon(
                      entry.included
                          ? Icons.remove_circle_outline
                          : Icons.add_circle_outline,
                      size: 16,
                    ),
                    label: Text(
                      entry.included ? 'No cuento este ítem' : 'Contar',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      setState(() {
                        entry.included = !entry.included;
                      });
                      setRowState(() {});
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  if (entry.included) ...[
                    const SizedBox(width: 12),
                    TextButton.icon(
                      icon: Icon(
                        entry.showNotes ? Icons.note : Icons.note_add_outlined,
                        size: 16,
                      ),
                      label: Text(
                        entry.showNotes ? 'Ocultar nota' : 'Añadir nota',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        setState(() => entry.showNotes = !entry.showNotes);
                        setRowState(() {});
                      },
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ],
              ),
              if (entry.included && entry.showNotes)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: TextFormField(
                    controller: entry.notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notas (opcional)',
                      isDense: true,
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    ),
                    maxLines: 2,
                  ),
                ),
              const Divider(height: 16),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBlind = _task?.mode == 'blind';
    final includedCount = _entries.where((e) => e.included).length;

    return Scaffold(
      appBar: BaseAppBar(
        titleCode: 'Orden de trabajo',
        goBackBool: true,
        widgets: _task != null
            ? [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Chip(
                    label: Text(
                      isBlind ? 'Ciego' : 'Informado',
                      style: const TextStyle(fontSize: 11),
                    ),
                    padding: EdgeInsets.zero,
                  ),
                )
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
              : _displayRows.isEmpty
                  ? const Center(child: Text('No hay ítems en esta tarea.'))
                  : ListView.builder(
                      itemCount: _displayRows.length,
                      itemBuilder: (context, index) {
                        final row = _displayRows[index];
                        if (row.isHeader) return _buildSlotHeader(row);
                        return _buildItemRow(row.entryIndex!);
                      },
                    ),
      bottomNavigationBar: _loading || _error != null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$includedCount de ${_entries.length} ítems a enviar',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.outline,
                          fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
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
                  ],
                ),
              ),
            ),
    );
  }
}
