import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/inventory_ui_helpers.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Visual card shown in place of the article expansion when the operator has
/// marked an article as "not found in the warehouse" (SPEC-018).
///
/// Renders SKU + description with strikethrough, a red "No encontrado en
/// almacén" chip, the operator's notes (if any) and an "Undo" button that
/// fires DELETE /results/{id} through the controller.
class NotFoundCard extends StatelessWidget {
  final CountEntry entry;
  final InventoryEntriesController controller;
  final bool readOnly;

  const NotFoundCard({
    super.key,
    required this.entry,
    required this.controller,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final notes = entry.notesController.text.trim();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.red.shade50.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(Icons.search_off_rounded,
                      size: 16, color: Colors.red.shade700),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: SkuBadge(sku: entry.skuCode)),
                          const SizedBox(width: 6),
                          _NotFoundChip(),
                        ],
                      ),
                      if (entry.shortDesc.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          entry.shortDesc,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.red.shade900,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: Colors.red.shade400,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (notes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: cs.surface.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.format_quote,
                                  size: 14, color: cs.outline),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  notes,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      // Notas ya mostradas arriba: solo el estado y la hora.
                      if (entry.remoteId != null)
                        ReportedLine(
                          text: 'Reportado: no encontrado',
                          at: entry.reportedAt,
                          color: Colors.red.shade700,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (!readOnly) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  if (entry.saving)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (entry.saveError != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Tooltip(
                        message: entry.saveError!,
                        child: Icon(Icons.error_outline,
                            color: Colors.red.shade700, size: 16),
                      ),
                    ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: entry.saving
                        ? null
                        : () => controller.unmarkNotFound(entry),
                    icon: const Icon(Icons.undo, size: 16),
                    label: const Text('Deshacer'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotFoundChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.red.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade400),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 11, color: Colors.red.shade700),
          const SizedBox(width: 3),
          Text('No encontrado en almacén',
              style: TextStyle(
                fontSize: 10,
                color: Colors.red.shade700,
                fontWeight: FontWeight.w700,
              )),
        ],
      ),
    );
  }
}
