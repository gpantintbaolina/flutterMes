import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/add_unexpected_item_dialog.dart';
import 'package:flutter_application_1/components/sga_inventory/entry_row.dart';
import 'package:flutter_application_1/components/sga_inventory/inventory_ui_helpers.dart';
import 'package:flutter_application_1/components/sga_inventory/kit_count.dart';
import 'package:flutter_application_1/components/sga_inventory/slot_search_picker.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Layout for cases 1, 1', 3, 3', 5: operator walks slot by slot.
class SlotsFirstLayout extends StatelessWidget {
  final WorkOrderResponse response;
  final InventoryEntriesController controller;
  final ValueNotifier<int?>? highlightSlotId;

  const SlotsFirstLayout({
    super.key,
    required this.response,
    required this.controller,
    this.highlightSlotId,
  });

  @override
  Widget build(BuildContext context) {
    final task = response.task;
    final readOnly = task.isSubmitted;

    if (response.slots.isEmpty) {
      final isAllWarehouse = task.slotScope == 'all';
      return InventoryEmptyState(
        icon: isAllWarehouse
            ? Icons.qr_code_scanner
            : Icons.location_off_outlined,
        message: isAllWarehouse
            ? 'Inventario de todo el almacén'
            : 'No hay slots en esta tarea.',
        hint: isAllWarehouse
            ? 'Usa el botón QR de la barra superior o el botón "Añadir artículo encontrado" para registrar artículos por ubicación.'
            : 'Si crees que es un error, contacta con el supervisor o recarga la tarea.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      itemCount: response.slots.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _buildIntro(context, task);
        final slot = response.slots[i - 1];
        return _SlotCard(
          slot: slot,
          response: response,
          controller: controller,
          readOnly: readOnly,
          startExpanded: i == 1,
          highlightSlotId: highlightSlotId,
        );
      },
    );
  }

  Widget _buildIntro(BuildContext context, WorkOrderTask task) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      child: Row(
        children: [
          Icon(Icons.format_list_bulleted_rounded, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text(
            'RECORRE SLOT POR SLOT',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
          const Spacer(),
          Text(
            '${response.slots.length} slots',
            style: TextStyle(
                fontSize: 11, color: cs.outline, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SlotCard extends StatefulWidget {
  final WorkOrderSlot slot;
  final WorkOrderResponse response;
  final InventoryEntriesController controller;
  final bool readOnly;
  final bool startExpanded;
  final ValueNotifier<int?>? highlightSlotId;

  const _SlotCard({
    required this.slot,
    required this.response,
    required this.controller,
    required this.readOnly,
    required this.startExpanded,
    this.highlightSlotId,
  });

  @override
  State<_SlotCard> createState() => _SlotCardState();
}

class _SlotCardState extends State<_SlotCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.startExpanded;
    widget.highlightSlotId?.addListener(_onHighlight);
  }

  @override
  void dispose() {
    widget.highlightSlotId?.removeListener(_onHighlight);
    super.dispose();
  }

  void _onHighlight() {
    if (widget.highlightSlotId?.value != widget.slot.id) return;
    setState(() => _expanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
          alignment: 0.1,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.slot;
    final task = widget.response.task;
    final cs = Theme.of(context).colorScheme;

    final preloadedArticleIds =
        slot.preloadedArticles.map((p) => p.articleId).toSet();
    final unexpectedEntries = widget.controller.entriesList
        .where((e) =>
            e.slotId == slot.id && !preloadedArticleIds.contains(e.articleId))
        .toList();

    // Ensure CountEntry exists for each preloaded pair (lazy seed).
    final preloadedEntries = <CountEntry>[];
    for (final art in slot.preloadedArticles) {
      preloadedEntries
          .add(_seedEntry(widget.controller, widget.response, slot, art));
    }

    // TOBALINA-1037: kits del hueco (lotes planificados + encontrados).
    final (kitsCounted, kitsTotal) = task.includesKits
        ? slotKitProgress(widget.response, widget.controller, slot.id)
        : (0, 0);

    final totalCount =
        preloadedEntries.length + unexpectedEntries.length + kitsTotal;
    final reported = [...preloadedEntries, ...unexpectedEntries]
            .where((e) => e.remoteId != null && e.included)
            .length +
        kitsCounted;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 1),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SlotBadge(code: slot.code),
                            if (unexpectedEntries.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              const UnexpectedChip(),
                            ],
                          ],
                        ),
                        if ((slot.denominacion ?? '').isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            slot.denominacion!,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13.5),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if ((slot.dependency ?? '').isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            slot.dependency!,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: cs.outline,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (totalCount > 0)
                              CountPill(
                                reported: reported,
                                total: totalCount,
                              )
                            else if (task.isBlind)
                              _HintPill(
                                icon: Icons.touch_app_outlined,
                                text: task.includesArticles
                                    ? 'Añade los artículos que encuentres'
                                    : 'Añade los kits que encuentres',
                              )
                            else
                              _HintPill(
                                icon: Icons.info_outline,
                                text: 'Sin artículos planificados',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(Icons.expand_more),
                    ),
                    onPressed: () => setState(() => _expanded = !_expanded),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(height: 1, color: cs.outline.withValues(alpha: 0.15)),
                  if (preloadedEntries.isEmpty &&
                      unexpectedEntries.isEmpty &&
                      kitsTotal == 0 &&
                      !widget.readOnly)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                      child: Text(
                        'Aún no has reportado ningún artículo en este slot.',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: cs.outline,
                        ),
                      ),
                    ),
                  for (final entry in preloadedEntries)
                    EntryRow(
                      entry: entry,
                      controller: widget.controller,
                      isBlind: task.isBlind,
                      readOnly: widget.readOnly,
                    ),
                  for (final entry in unexpectedEntries)
                    EntryRow(
                      entry: entry,
                      controller: widget.controller,
                      isBlind: task.isBlind,
                      readOnly: widget.readOnly,
                    ),
                  if (task.includesKits)
                    ...buildSlotKitRows(
                      response: widget.response,
                      controller: widget.controller,
                      slotId: slot.id,
                      slotCode: slot.code,
                      readOnly: widget.readOnly,
                    ),
                  if (!widget.readOnly && task.includesKits)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.all_inbox_outlined, size: 18),
                        label: const Text('Añadir kit a este slot'),
                        onPressed: () => AddUnexpectedKitDialog.show(
                          context,
                          response: widget.response,
                          controller: widget.controller,
                          preselectedSlot: SlotSearchResult(
                            id: slot.id,
                            code: slot.code,
                            denominacion: slot.denominacion,
                            dependency: slot.dependency,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: cs.primary,
                          side: BorderSide(
                              color: cs.primary.withValues(alpha: 0.5)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  if (!widget.readOnly && task.includesArticles)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Añadir artículo a este slot'),
                        onPressed: () => _openAddDialog(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: cs.primary,
                          side: BorderSide(
                              color: cs.primary.withValues(alpha: 0.5)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 180),
          ),
        ],
      ),
    );
  }

  CountEntry _seedEntry(InventoryEntriesController controller,
      WorkOrderResponse response, WorkOrderSlot slot, PreloadedArticle art) {
    final task = response.task;
    final existing = controller.entryFor(slot.id, art.articleId);
    if (existing != null) return existing;

    String fmtQty(double q) =>
        q == q.truncateToDouble() ? q.toInt().toString() : q.toString();
    final entry = CountEntry(
      slotId: slot.id,
      slotCode: slot.code,
      slotDenominacion: slot.denominacion,
      slotDependency: slot.dependency,
      articleId: art.articleId,
      skuCode: art.skuCode,
      shortDesc: art.shortDesc,
      currentQuantity: art.currentQuantity,
      initialQuantityText: task.isInformed && art.currentQuantity != null
          ? fmtQty(art.currentQuantity!)
          : '',
    );
    controller.entries[entry.pairKey] = entry;
    return entry;
  }

  Future<void> _openAddDialog(BuildContext context) async {
    final slot = widget.slot;
    await AddUnexpectedItemDialog.show(
      context,
      taskId: widget.response.task.id,
      controller: widget.controller,
      preselectedSlot: SlotSearchResult(
        id: slot.id,
        code: slot.code,
        denominacion: slot.denominacion,
        dependency: slot.dependency,
      ),
    );
  }
}

class _HintPill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HintPill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: cs.outline),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(
                fontSize: 11,
                color: cs.outline,
                fontWeight: FontWeight.w500,
              )),
        ],
      ),
    );
  }
}
