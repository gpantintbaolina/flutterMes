import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/add_unexpected_item_dialog.dart';
import 'package:flutter_application_1/components/sga_inventory/entry_row.dart';
import 'package:flutter_application_1/components/sga_inventory/slot_search_picker.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Layout for cases 1, 1', 3, 3', 5: operator walks slot by slot, declaring
/// articles + quantities per slot.
///
/// - In `informed` mode: each slot lists its `preloaded_articles[]` as
///   editable rows.
/// - In `blind` mode: each slot starts empty and the operator adds findings
///   with the per-slot "Añadir artículo a este slot" button.
class SlotsFirstLayout extends StatelessWidget {
  final WorkOrderResponse response;
  final InventoryEntriesController controller;

  const SlotsFirstLayout({
    super.key,
    required this.response,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final task = response.task;
    final readOnly = task.isSubmitted;

    if (response.slots.isEmpty) {
      return const Center(
          child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('No hay slots en esta tarea.', textAlign: TextAlign.center),
      ));
    }

    return ListView.builder(
      itemCount: response.slots.length,
      itemBuilder: (context, i) {
        final slot = response.slots[i];
        // Unexpected entries the operator added for this slot in this or a
        // previous session that are not part of the slot's preloaded set.
        final preloadedArticleIds =
            slot.preloadedArticles.map((p) => p.articleId).toSet();
        final unexpectedEntries = controller.entriesList
            .where((e) =>
                e.slotId == slot.id &&
                !preloadedArticleIds.contains(e.articleId))
            .toList();

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ExpansionTile(
            initiallyExpanded: i == 0,
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
            title: Row(
              children: [
                Icon(Icons.location_on_outlined,
                    size: 16, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [
                      slot.code,
                      if (slot.denominacion != null &&
                          slot.denominacion!.isNotEmpty)
                        slot.denominacion!,
                      if (slot.dependency != null &&
                          slot.dependency!.isNotEmpty)
                        slot.dependency!,
                    ].join(' · '),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            children: [
              // Preloaded articles for this slot (only present in informed mode
              // — backend leaves the list empty in blind).
              for (final art in slot.preloadedArticles)
                _buildPreloadedRow(slot, art, readOnly),
              // Operator-added findings for this slot.
              for (final entry in unexpectedEntries)
                EntryRow(
                  entry: entry,
                  controller: controller,
                  isBlind: task.isBlind,
                  readOnly: readOnly,
                ),
              if (!readOnly)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Añadir artículo a este slot',
                          style: TextStyle(fontSize: 12)),
                      onPressed: () => _openAddDialog(context, slot),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPreloadedRow(
      WorkOrderSlot slot, PreloadedArticle art, bool readOnly) {
    // Ensure a CountEntry exists for the planned pair. The controller created
    // it during hydration if there was a my_results match; otherwise create
    // one lazily on first access.
    CountEntry? entry = controller.entryFor(slot.id, art.articleId);
    entry ??= _seedEntry(slot, art);
    return EntryRow(
      entry: entry,
      controller: controller,
      isBlind: response.task.isBlind,
      readOnly: readOnly,
    );
  }

  CountEntry _seedEntry(WorkOrderSlot slot, PreloadedArticle art) {
    final task = response.task;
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

  Future<void> _openAddDialog(BuildContext context, WorkOrderSlot slot) async {
    await AddUnexpectedItemDialog.show(
      context,
      taskId: response.task.id,
      controller: controller,
      preselectedSlot: SlotSearchResult(
        id: slot.id,
        code: slot.code,
        denominacion: slot.denominacion,
        dependency: slot.dependency,
      ),
      // Article still has to be chosen via the picker.
      preselectedArticle: null,
    );
  }
}
