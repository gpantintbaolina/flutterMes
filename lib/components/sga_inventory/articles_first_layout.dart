import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/add_unexpected_item_dialog.dart';
import 'package:flutter_application_1/components/sga_inventory/article_search_picker.dart';
import 'package:flutter_application_1/components/sga_inventory/entry_row.dart';
import 'package:flutter_application_1/components/sga_inventory/inventory_ui_helpers.dart';
import 'package:flutter_application_1/components/sga_inventory/mark_not_found_sheet.dart';
import 'package:flutter_application_1/components/sga_inventory/not_found_card.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Layout for cases 2 and 2': operator walks the article list, declaring
/// where each article was found.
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
      return const InventoryEmptyState(
        icon: Icons.inventory_2_outlined,
        message: 'No hay artículos en esta tarea.',
        hint:
            'Si crees que es un error, contacta con el supervisor o recarga la tarea.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      itemCount: response.articles.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _buildIntro(context);
        final art = response.articles[i - 1];
        return _ArticleCard(
          article: art,
          response: response,
          controller: controller,
          readOnly: readOnly,
          startExpanded: i == 1,
        );
      },
    );
  }

  Widget _buildIntro(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      child: Row(
        children: [
          Icon(Icons.inventory_2_rounded, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text(
            'BUSCA ARTÍCULO POR ARTÍCULO',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
          const Spacer(),
          Text(
            '${response.articles.length} artículos',
            style: TextStyle(
                fontSize: 11, color: cs.outline, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ArticleCard extends StatefulWidget {
  final WorkOrderArticle article;
  final WorkOrderResponse response;
  final InventoryEntriesController controller;
  final bool readOnly;
  final bool startExpanded;

  const _ArticleCard({
    required this.article,
    required this.response,
    required this.controller,
    required this.readOnly,
    required this.startExpanded,
  });

  @override
  State<_ArticleCard> createState() => _ArticleCardState();
}

class _ArticleCardState extends State<_ArticleCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.startExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.article;
    final task = widget.response.task;
    final cs = Theme.of(context).colorScheme;

    // SPEC-018 short-circuit: if the operator has flagged the article as
    // not-found-in-warehouse, render the dedicated card instead of the
    // expansion.
    final notFoundEntry = widget.controller.entryForNotFound(art.id);
    if (notFoundEntry != null) {
      return NotFoundCard(
        entry: notFoundEntry,
        controller: widget.controller,
        readOnly: widget.readOnly,
      );
    }

    final preloadedSlotIds = art.preloadedSlots.map((p) => p.slotId).toSet();
    final unexpectedEntries = widget.controller.entriesList
        .where((e) =>
            !e.notFound &&
            e.articleId == art.id &&
            !preloadedSlotIds.contains(e.slotId))
        .toList();

    final preloadedEntries = <CountEntry>[];
    for (final slot in art.preloadedSlots) {
      preloadedEntries
          .add(_seedEntry(widget.controller, widget.response, art, slot));
    }
    final totalCount = preloadedEntries.length + unexpectedEntries.length;
    final reported = [...preloadedEntries, ...unexpectedEntries]
        .where((e) => e.remoteId != null && e.included)
        .length;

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
                            SkuBadge(sku: art.skuCode),
                            if (unexpectedEntries.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              const UnexpectedChip(),
                            ],
                          ],
                        ),
                        if (art.shortDesc.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            art.shortDesc,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13.5),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (totalCount > 0)
                              CountPill(
                                reported: reported,
                                total: totalCount,
                                label: 'slots',
                              )
                            else if (task.isBlind)
                              _HintPill(
                                icon: Icons.touch_app_outlined,
                                text: 'Indica los slots donde lo encontraste',
                              )
                            else
                              _HintPill(
                                icon: Icons.info_outline,
                                text: 'Sin slots planificados',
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
                      !widget.readOnly)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                      child: Text(
                        'Aún no has reportado este artículo en ningún slot.',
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
                      showSlotInsteadOfArticle: true,
                    ),
                  for (final entry in unexpectedEntries)
                    EntryRow(
                      entry: entry,
                      controller: widget.controller,
                      isBlind: task.isBlind,
                      readOnly: widget.readOnly,
                      showSlotInsteadOfArticle: true,
                    ),
                  if (!widget.readOnly)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.add_location_alt_outlined,
                            size: 18),
                        label: const Text('Añadir slot a este artículo'),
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
                  if (!widget.readOnly)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                      child: TextButton.icon(
                        icon: Icon(Icons.search_off_rounded,
                            size: 16, color: Colors.red.shade700),
                        label: Text(
                          'Marcar como no encontrado en el almacén',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => _openMarkNotFound(context),
                        style: TextButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 6),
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

  Future<void> _openMarkNotFound(BuildContext context) async {
    final art = widget.article;
    await MarkNotFoundSheet.show(
      context,
      controller: widget.controller,
      articleId: art.id,
      skuCode: art.skuCode,
      shortDesc: art.shortDesc,
    );
  }

  CountEntry _seedEntry(
    InventoryEntriesController controller,
    WorkOrderResponse response,
    WorkOrderArticle art,
    PreloadedSlot slot,
  ) {
    final existing = controller.entryFor(slot.slotId, art.id);
    if (existing != null) return existing;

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
      initialQuantityText:
          response.task.isInformed && slot.currentQuantity != null
              ? fmtQty(slot.currentQuantity!)
              : '',
    );
    controller.entries[entry.pairKey] = entry;
    return entry;
  }

  Future<void> _openAddDialog(BuildContext context) async {
    final art = widget.article;
    await AddUnexpectedItemDialog.show(
      context,
      taskId: widget.response.task.id,
      controller: widget.controller,
      preselectedArticle: ArticleSearchResult(
        id: art.id,
        skuCode: art.skuCode,
        shortDesc: art.shortDesc,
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
