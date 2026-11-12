import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/inventory_ui_helpers.dart';
import 'package:flutter_application_1/components/sga_inventory/slot_search_picker.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

// TOBALINA-1037: conteo de kits en las tareas de inventario.
//
// - Cada lote de kit (`work-order` → `kits[]`) se cuenta en su hueco con
//   [KitCountSheet]: unidades contadas y, si la tarea cuenta piezas
//   (`count_kit_components`), "¿Está completo?" + una cantidad por artículo
//   de la receta (piezas en TODOS los kits del lote).
// - El conteo se guarda al momento (`POST kit-results`), igual que los
//   artículos (`POST results`); el envío final no reenvía nada.

String _fmtQty(double q) =>
    q == q.truncateToDouble() ? q.toInt().toString() : q.toString();

/// Kits conocidos por id (de la orden de trabajo y de las búsquedas), para
/// poder nombrar los conteos de kits inesperados.
class KitInfoCache {
  KitInfoCache._();
  static final Map<int, InventoryKitInfo> _byId = {};

  static InventoryKitInfo? get(int id) => _byId[id];

  static void put(InventoryKitInfo kit) {
    if (kit.id != 0) _byId[kit.id] = kit;
  }

  static void addFromResponse(WorkOrderResponse response) {
    for (final k in response.kits) {
      put(k.kit);
    }
  }

  /// Completa la caché con `searchable-kits` si hay conteos de kits que no
  /// están en la orden de trabajo (inesperados de una sesión anterior).
  static Future<bool> ensureFor(
      BuildContext context, WorkOrderResponse response) async {
    final missing = response.myKitResults
        .map((r) => r.kitId)
        .where((id) => get(id) == null)
        .toSet();
    if (missing.isEmpty) return false;
    final found = await searchKits(context, response.task.id, '');
    for (final k in found) {
      put(k);
    }
    return found.any((k) => missing.contains(k.id));
  }

  static Future<List<InventoryKitInfo>> searchKits(
      BuildContext context, int taskId, String search) async {
    final q = search.trim();
    final res = await GetHttpClientCustom().getDio(
      context: context,
      urlPath: 'api/v1/sga/inventory-tasks/$taskId/searchable-kits'
          '${q.isNotEmpty ? '?search=${Uri.encodeQueryComponent(q)}' : ''}',
      loader: false,
    );
    final raw = (res is Map && res['data'] is List) ? res['data'] as List : [];
    final out = raw
        .whereType<Map>()
        .map((e) => InventoryKitInfo.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    for (final k in out) {
      put(k);
    }
    return out;
  }
}

// ─── Hoja de conteo ───────────────────────────────────────────────────────────

class KitCountSheet extends StatefulWidget {
  final InventoryEntriesController controller;
  final WorkOrderTask task;
  final int slotId;
  final String slotCode;
  final InventoryKitInfo kit;
  final WorkOrderKit? lot;
  final MyKitResult? existing;
  final bool readOnly;

  const KitCountSheet({
    super.key,
    required this.controller,
    required this.task,
    required this.slotId,
    required this.slotCode,
    required this.kit,
    this.lot,
    this.existing,
    this.readOnly = false,
  });

  static Future<bool?> show(
    BuildContext context, {
    required InventoryEntriesController controller,
    required WorkOrderTask task,
    required int slotId,
    required String slotCode,
    required InventoryKitInfo kit,
    WorkOrderKit? lot,
    bool readOnly = false,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => KitCountSheet(
        controller: controller,
        task: task,
        slotId: slotId,
        slotCode: slotCode,
        kit: kit,
        lot: lot,
        existing: controller.kitResultFor(slotId, kit.id),
        readOnly: readOnly,
      ),
    );
  }

  @override
  State<KitCountSheet> createState() => _KitCountSheetState();
}

class _KitCountSheetState extends State<KitCountSheet> {
  late final TextEditingController _unitsCtrl;
  late final TextEditingController _notesCtrl;
  final Map<int, TextEditingController> _compCtrls = {};
  bool _complete = true;
  bool _saving = false;
  String? _error;

  bool get _countComponents => widget.task.countKitComponents;

  double get _units => double.tryParse(_unitsCtrl.text.trim()) ?? 0;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final lot = widget.lot;

    String unitsText = '';
    if (existing != null) {
      unitsText = _fmtQty(existing.countedQuantity);
    } else if (widget.task.isInformed && lot?.currentQuantity != null) {
      unitsText = _fmtQty(lot!.currentQuantity!);
    }
    _unitsCtrl = TextEditingController(text: unitsText);
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');

    if (_countComponents) {
      Map<int, double>? initial;
      if (existing?.components != null) {
        initial = existing!.components;
        _complete = existing.isComplete ?? _matchesRecipe(initial!);
      } else if (widget.task.isInformed && lot?.currentComponents != null) {
        initial = lot!.currentComponents;
        _complete = !lot.isIncomplete;
      } else {
        _complete = true;
      }
      for (final r in widget.kit.recipe) {
        final q = initial != null
            ? (initial[r.articleId] ?? 0)
            : r.quantityPerKit * _units;
        _compCtrls[r.articleId] = TextEditingController(text: _fmtQty(q));
      }
      // Piezas del lote que no están en la receta (no debería pasar).
      initial?.forEach((id, q) {
        _compCtrls.putIfAbsent(
            id, () => TextEditingController(text: _fmtQty(q)));
      });
      if (_complete) _applyRecipe();
    }
  }

  @override
  void dispose() {
    _unitsCtrl.dispose();
    _notesCtrl.dispose();
    for (final c in _compCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _matchesRecipe(Map<int, double> comps) {
    for (final r in widget.kit.recipe) {
      if ((comps[r.articleId] ?? 0) + 1e-6 < r.quantityPerKit * _units) {
        return false;
      }
    }
    return true;
  }

  /// Kit completo: cada pieza = cantidad por kit × unidades contadas.
  void _applyRecipe() {
    for (final r in widget.kit.recipe) {
      _compCtrls[r.articleId]?.text = _fmtQty(r.quantityPerKit * _units);
    }
  }

  String _labelFor(int articleId) {
    for (final r in widget.kit.recipe) {
      if (r.articleId == articleId) {
        return [r.skuCode, r.shortDesc].where((e) => e.isNotEmpty).join(' — ');
      }
    }
    return 'Artículo #$articleId';
  }

  double? _recipeQty(int articleId) {
    for (final r in widget.kit.recipe) {
      if (r.articleId == articleId) return r.quantityPerKit * _units;
    }
    return null;
  }

  Future<void> _save() async {
    final text = _unitsCtrl.text.trim();
    final units = double.tryParse(text);
    if (text.isEmpty || units == null || units < 0) {
      setState(() => _error = 'Indica las unidades contadas (>= 0)');
      return;
    }
    Map<int, double>? components;
    if (_countComponents) {
      components = {};
      for (final e in _compCtrls.entries) {
        final q = double.tryParse(e.value.text.trim());
        if (q == null || q < 0) {
          setState(
              () => _error = 'Cantidad inválida en ${_labelFor(e.key)} (>= 0)');
          return;
        }
        components[e.key] = q;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.saveKitResult(
        slotId: widget.slotId,
        kitId: widget.kit.id,
        kitStockId: widget.lot?.kitStockId ?? widget.existing?.kitStockId,
        quantity: units,
        isComplete: _countComponents ? _complete : null,
        components: components,
        notes: _notesCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitar conteo'),
        content: const Text('¿Quitar el conteo de este kit en el hueco?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Quitar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.deleteKitResult(existing);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lot = widget.lot;
    final ro = widget.readOnly || _saving;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.all_inbox_outlined, color: cs.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Contar kit',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SlotBadge(code: widget.slotCode),
                if (widget.kit.skuCode.isNotEmpty)
                  SkuBadge(sku: widget.kit.skuCode),
                if (lot == null) const UnexpectedChip(),
              ],
            ),
            const SizedBox(height: 6),
            Text(
                widget.kit.name.isEmpty
                    ? 'Kit #${widget.kit.id}'
                    : widget.kit.name,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            if (widget.task.isInformed && lot?.currentQuantity != null) ...[
              const SizedBox(height: 4),
              Text(
                'Sistema: ${_fmtQty(lot!.currentQuantity!)} kit(s)'
                '${lot.isIncomplete ? ' · incompleto' : ''}',
                style: TextStyle(fontSize: 12, color: cs.outline),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _unitsCtrl,
              enabled: !ro,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Unidades contadas',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) {
                if (_countComponents && _complete) _applyRecipe();
                setState(() {});
              },
            ),
            if (_countComponents) ...[
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('¿Está completo?'),
                subtitle: Text(
                  _complete
                      ? 'Todas las piezas de la receta en cada kit'
                      : 'Indica las piezas que hay realmente',
                  style: const TextStyle(fontSize: 12),
                ),
                value: _complete,
                onChanged: ro
                    ? null
                    : (v) => setState(() {
                          _complete = v;
                          if (v) _applyRecipe();
                        }),
              ),
              Text('Piezas en todos los kits del hueco',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: cs.outline)),
              const SizedBox(height: 6),
              ..._compCtrls.entries.map((e) {
                final recipeQty = _recipeQty(e.key);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_labelFor(e.key),
                                style: const TextStyle(fontSize: 13)),
                            if (recipeQty != null)
                              Text('Receta: ${_fmtQty(recipeQty)}',
                                  style: TextStyle(
                                      fontSize: 11, color: cs.outline)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: e.value,
                          enabled: !ro && !_complete,
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              enabled: !ro,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notas',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12.5)),
            ],
            const SizedBox(height: 14),
            if (!widget.readOnly)
              Row(
                children: [
                  if (widget.existing != null)
                    TextButton.icon(
                      onPressed: _saving ? null : _delete,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Quitar'),
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                    ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Guardar conteo'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Filas de kit ─────────────────────────────────────────────────────────────

/// Una fila de kit en un hueco: lote planificado ([lot]) o conteo inesperado.
class KitCountRow extends StatelessWidget {
  /// Piezas contadas del kit: "SKU1 ×2 · SKU2 ×1" (nombre de la receta).
  String? _componentsDetail(Map<int, double>? comps) {
    if (comps == null || comps.isEmpty) return null;
    final labels = {
      for (final r in kit.recipe)
        r.articleId: r.skuCode.isNotEmpty ? r.skuCode : r.shortDesc,
    };
    return 'Piezas: ${comps.entries.map((e) {
      final l = labels[e.key];
      return '${(l == null || l.isEmpty) ? '#${e.key}' : l} ×${_fmtQty(e.value)}';
    }).join(' · ')}';
  }

  final InventoryEntriesController controller;
  final WorkOrderTask task;
  final int slotId;
  final String slotCode;
  final InventoryKitInfo kit;
  final WorkOrderKit? lot;
  final bool readOnly;

  const KitCountRow({
    super.key,
    required this.controller,
    required this.task,
    required this.slotId,
    required this.slotCode,
    required this.kit,
    this.lot,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final result = controller.kitResultFor(slotId, kit.id);
    final counted = result != null;
    final incompleteCount = result?.isComplete == false;

    return InkWell(
      onTap: readOnly && !counted
          ? null
          : () => KitCountSheet.show(
                context,
                controller: controller,
                task: task,
                slotId: slotId,
                slotCode: slotCode,
                kit: kit,
                lot: lot,
                readOnly: readOnly,
              ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.all_inbox_outlined, size: 20, color: cs.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (kit.skuCode.isNotEmpty) SkuBadge(sku: kit.skuCode),
                      if (lot == null || (result?.isUnexpected ?? false))
                        const UnexpectedChip(),
                      if (task.isInformed && (lot?.isIncomplete ?? false))
                        _Chip(text: 'Incompleto', color: Colors.orange),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(kit.name.isEmpty ? 'Kit #${kit.id}' : kit.name,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600)),
                  if (task.isInformed && lot?.currentQuantity != null)
                    Text('Sistema: ${_fmtQty(lot!.currentQuantity!)} kit(s)',
                        style: TextStyle(fontSize: 11.5, color: cs.outline)),
                  // Lo que el servidor ya tiene guardado de este kit.
                  if (result != null)
                    ReportedLine(
                      text: 'Reportado: ${_fmtQty(result.countedQuantity)} '
                          'kit(s)${incompleteCount ? ' · incompleto' : ''}',
                      at: result.countedAt,
                      detail: _componentsDetail(result.components),
                      notes: result.notes,
                      color: incompleteCount
                          ? Colors.orange.shade800
                          : Colors.green.shade700,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (counted)
              _Chip(
                text: incompleteCount ? 'Incompleto' : 'Contado',
                color: incompleteCount ? Colors.orange : Colors.green,
              )
            else
              _Chip(text: 'Pendiente', color: Colors.grey),
            if (!readOnly) Icon(Icons.chevron_right, color: cs.outline),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final MaterialColor color;
  const _Chip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.shade200),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color.shade800)),
    );
  }
}

/// Kits de un hueco: lotes planificados + conteos inesperados del operario.
List<Widget> buildSlotKitRows({
  required WorkOrderResponse response,
  required InventoryEntriesController controller,
  required int slotId,
  required String slotCode,
  required bool readOnly,
}) {
  final task = response.task;
  final lots = response.kits.where((k) => k.slotId == slotId).toList();
  final lotKitIds = lots.map((l) => l.kitId).toSet();
  final extra = controller.kitResultsList
      .where((r) => r.slotId == slotId && !lotKitIds.contains(r.kitId))
      .toList();
  return [
    for (final lot in lots)
      KitCountRow(
        controller: controller,
        task: task,
        slotId: slotId,
        slotCode: slotCode,
        kit: lot.kit,
        lot: lot,
        readOnly: readOnly,
      ),
    for (final r in extra)
      KitCountRow(
        controller: controller,
        task: task,
        slotId: slotId,
        slotCode: slotCode,
        kit: KitInfoCache.get(r.kitId) ??
            InventoryKitInfo(
                id: r.kitId, name: '', skuCode: '', recipe: const []),
        readOnly: readOnly,
      ),
  ];
}

/// (contados, total) de kits de un hueco, para el contador de la tarjeta.
(int, int) slotKitProgress(WorkOrderResponse response,
    InventoryEntriesController controller, int slotId) {
  final lots = response.kits.where((k) => k.slotId == slotId).toList();
  final lotKitIds = lots.map((l) => l.kitId).toSet();
  final extra = controller.kitResultsList
      .where((r) => r.slotId == slotId && !lotKitIds.contains(r.kitId))
      .length;
  final countedLots = lots
      .where((l) => controller.kitResultFor(slotId, l.kitId) != null)
      .length;
  return (countedLots + extra, lots.length + extra);
}

/// Panel con los kits agrupados por hueco. [excludeSlotIds]: huecos que ya
/// se pintan en otro sitio (tarjetas de slot del layout por slots).
class InventoryKitsPanel extends StatelessWidget {
  final WorkOrderResponse response;
  final InventoryEntriesController controller;
  final bool readOnly;
  final Set<int> excludeSlotIds;
  final bool shrinkWrap;

  const InventoryKitsPanel({
    super.key,
    required this.response,
    required this.controller,
    required this.readOnly,
    this.excludeSlotIds = const {},
    this.shrinkWrap = false,
  });

  /// ¿Hay algo que pintar fuera de [excludeSlotIds]?
  static bool hasContent(WorkOrderResponse response,
      InventoryEntriesController controller, Set<int> excludeSlotIds) {
    return response.kits.any((k) => !excludeSlotIds.contains(k.slotId)) ||
        controller.kitResultsList
            .any((r) => !excludeSlotIds.contains(r.slotId));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // slotId → código, en orden de aparición.
    final slots = <int, String>{};
    for (final k in response.kits) {
      if (!excludeSlotIds.contains(k.slotId)) {
        slots.putIfAbsent(k.slotId, () => k.slotCode);
      }
    }
    for (final r in controller.kitResultsList) {
      if (excludeSlotIds.contains(r.slotId)) continue;
      String? code;
      for (final s in response.slots) {
        if (s.id == r.slotId) code = s.code;
      }
      slots.putIfAbsent(r.slotId, () => code ?? '#${r.slotId}');
    }

    if (slots.isEmpty) {
      return InventoryEmptyState(
        icon: Icons.all_inbox_outlined,
        message: 'No hay kits planificados en esta tarea.',
        hint: readOnly
            ? null
            : 'Usa "Añadir kit encontrado" para registrar los kits que '
                'encuentres en una ubicación.',
      );
    }

    final children = <Widget>[];
    slots.forEach((slotId, code) {
      children.add(Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cs.outline.withValues(alpha: 0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Row(children: [SlotBadge(code: code)]),
            ),
            ...buildSlotKitRows(
              response: response,
              controller: controller,
              slotId: slotId,
              slotCode: code,
              readOnly: readOnly,
            ),
            const SizedBox(height: 4),
          ],
        ),
      ));
    });

    return ListView(
      shrinkWrap: shrinkWrap,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      children: children,
    );
  }
}

// ─── Alta de kit encontrado ───────────────────────────────────────────────────

/// Registra un kit encontrado (esperado o no) en un hueco: elige hueco
/// (`searchable-slots`) y kit (`searchable-kits`) y abre [KitCountSheet].
class AddUnexpectedKitDialog extends StatefulWidget {
  final WorkOrderResponse response;
  final InventoryEntriesController controller;
  final SlotSearchResult? preselectedSlot;

  const AddUnexpectedKitDialog({
    super.key,
    required this.response,
    required this.controller,
    this.preselectedSlot,
  });

  static Future<void> show(
    BuildContext context, {
    required WorkOrderResponse response,
    required InventoryEntriesController controller,
    SlotSearchResult? preselectedSlot,
  }) async {
    final picked =
        await showModalBottomSheet<(SlotSearchResult, InventoryKitInfo)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddUnexpectedKitDialog(
        response: response,
        controller: controller,
        preselectedSlot: preselectedSlot,
      ),
    );
    if (picked == null || !context.mounted) return;
    final (slot, kit) = picked;
    WorkOrderKit? lot;
    for (final k in response.kits) {
      if (k.slotId == slot.id && k.kitId == kit.id) lot = k;
    }
    await KitCountSheet.show(
      context,
      controller: controller,
      task: response.task,
      slotId: slot.id,
      slotCode: slot.code,
      kit: lot?.kit ?? kit,
      lot: lot,
    );
  }

  @override
  State<AddUnexpectedKitDialog> createState() => _AddUnexpectedKitDialogState();
}

class _AddUnexpectedKitDialogState extends State<AddUnexpectedKitDialog> {
  SlotSearchResult? _slot;
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<InventoryKitInfo> _kits = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _slot = widget.preselectedSlot;
    WidgetsBinding.instance.addPostFrameCallback((_) => _search(''));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final kits =
          await KitInfoCache.searchKits(context, widget.response.task.id, q);
      if (!mounted) return;
      setState(() {
        _kits = kits;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(e)?.toString() ?? 'Error buscando kits';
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

  void _pickKit(InventoryKitInfo kit) {
    final slot = _slot;
    if (slot == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Selecciona primero la ubicación'));
      return;
    }
    Navigator.of(context).pop((slot, kit));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.all_inbox_outlined, color: cs.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Añadir kit encontrado',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_slot != null)
                Row(
                  children: [
                    SlotBadge(code: _slot!.code),
                    const Spacer(),
                    if (widget.preselectedSlot == null)
                      TextButton(
                        onPressed: () => setState(() => _slot = null),
                        child: const Text('Cambiar'),
                      ),
                  ],
                )
              else
                SlotSearchPicker(
                  taskId: widget.response.task.id,
                  onSelected: (s) => setState(() => _slot = s),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  labelText: 'Kit',
                  hintText: 'Buscar kit por nombre o SKU…',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(
                      const Duration(milliseconds: 300), () => _search(v));
                },
              ),
              const SizedBox(height: 8),
              if (_loading) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(_error!,
                      style: TextStyle(color: Colors.red.shade700)),
                ),
              Expanded(
                child: _kits.isEmpty && !_loading
                    ? Center(
                        child: Text('Sin kits',
                            style: TextStyle(color: cs.outline)))
                    : ListView.separated(
                        itemCount: _kits.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final k = _kits[i];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.all_inbox_outlined),
                            title: Text(k.name),
                            subtitle: Text(
                                '${k.skuCode} · ${k.recipe.length} artículo(s)'),
                            onTap: () => _pickKit(k),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
