import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/add_unexpected_item_dialog.dart';
import 'package:flutter_application_1/components/sga_inventory/article_search_picker.dart';
import 'package:flutter_application_1/components/sga_inventory/entry_row.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Layout for cases 2 and 2': operator walks the article list, declaring in
/// which slots each article was found and how many.
///
/// - In `informed` mode: each article lists its `preloaded_slots[]` as
///   editable rows.
/// - In `blind` mode: each article starts empty and the operator adds slots
///   via the per-article "Añadir slot a este artículo" button.
class ArticlesFirstLayout extends StatelessWidget {
  final WorkOrderResponse response;
  final InventoryEntriesController controller;

  const ArticlesFirstLayout({
    super.key,
    required this.response,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final task = response.task;
    final readOnly = task.isSubmitted;

    if (response.articles.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No hay artículos en esta tarea.',
              textAlign: TextAlign.center),
        ),
      );
    }

    return ListView.builder(
      itemCount: response.articles.length,
      itemBuilder: (context, i) {
        final art = response.articles[i];
        final preloadedSlotIds =
            art.preloadedSlots.map((p) => p.slotId).toSet();
        final unexpectedEntries = controller.entriesList
            .where((e) =>
                e.articleId == art.id && !preloadedSlotIds.contains(e.slotId))
            .toList();

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ExpansionTile(
            initiallyExpanded: i == 0,
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
            title: Row(
              children: [
                Icon(Icons.inventory_2_outlined,
                    size: 16, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(art.skuCode,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (art.shortDesc.isNotEmpty)
                        Text(art.shortDesc,
                            style: const TextStyle(fontSize: 12),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
            children: [
              for (final slot in art.preloadedSlots)
                _buildPreloadedRow(art, slot, readOnly),
              for (final entry in unexpectedEntries)
                EntryRow(
                  entry: entry,
                  controller: controller,
                  isBlind: task.isBlind,
                  readOnly: readOnly,
                  showSlotInsteadOfArticle: true,
                ),
              if (!readOnly)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Añadir slot a este artículo',
                          style: TextStyle(fontSize: 12)),
                      onPressed: () => _openAddDialog(context, art),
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
      WorkOrderArticle art, PreloadedSlot slot, bool readOnly) {
    CountEntry? entry = controller.entryFor(slot.slotId, art.id);
    entry ??= _seedEntry(art, slot);
    return EntryRow(
      entry: entry,
      controller: controller,
      isBlind: response.task.isBlind,
      readOnly: readOnly,
      showSlotInsteadOfArticle: true,
    );
  }

  CountEntry _seedEntry(WorkOrderArticle art, PreloadedSlot slot) {
    final task = response.task;
    String fmtQty(double q) =>
        q == q.truncateToDouble() ? q.toInt().toString() : q.toString();
    final entry = CountEntry(
      slotId: slot.slotId,
      slotCode: slot.slotCode,
      slotDenominacion: slot.slotDenominacion,
      articleId: art.id,
      skuCode: art.skuCode,
      shortDesc: art.shortDesc,
      currentQuantity: slot.currentQuantity,
      initialQuantityText: task.isInformed && slot.currentQuantity != null
          ? fmtQty(slot.currentQuantity!)
          : '',
    );
    controller.entries[entry.pairKey] = entry;
    return entry;
  }

  Future<void> _openAddDialog(
      BuildContext context, WorkOrderArticle art) async {
    await AddUnexpectedItemDialog.show(
      context,
      taskId: response.task.id,
      controller: controller,
      preselectedSlot: null,
      preselectedArticle: ArticleSearchResult(
        id: art.id,
        skuCode: art.skuCode,
        shortDesc: art.shortDesc,
      ),
    );
  }
}
