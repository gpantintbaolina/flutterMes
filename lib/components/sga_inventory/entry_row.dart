import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Reusable editable row that renders a single [CountEntry].
///
/// - Shows SKU + description (+ "Stock actual" in informed mode).
/// - Quantity field with decimal keyboard, debounced save via the controller.
/// - "Añadir nota" toggle that expands the notes field.
/// - "No cuento este ítem" toggle that triggers a DELETE on persisted entries.
/// - Saving indicator (spinner / green check) and error chip with retry.
/// - "Encontrado" chip when [CountEntry.isUnexpected] is true.
///
/// Variant:
/// - [showSlotInsteadOfArticle] = true renders the slot info instead of the
///   article (used by `articles_first` layout, where the article is the group
///   header and each row represents a slot).
class EntryRow extends StatefulWidget {
  final CountEntry entry;
  final InventoryEntriesController controller;
  final bool isBlind;
  final bool readOnly;
  final bool showSlotInsteadOfArticle;

  const EntryRow({
    super.key,
    required this.entry,
    required this.controller,
    required this.isBlind,
    this.readOnly = false,
    this.showSlotInsteadOfArticle = false,
  });

  @override
  State<EntryRow> createState() => _EntryRowState();
}

class _EntryRowState extends State<EntryRow> {
  late final VoidCallback _qtyListener;
  late final VoidCallback _notesListener;

  @override
  void initState() {
    super.initState();
    _qtyListener = () {
      if (widget.readOnly) return;
      widget.controller.scheduleSave(widget.entry);
    };
    _notesListener = () {
      if (widget.readOnly) return;
      widget.controller.scheduleSave(widget.entry);
    };
    widget.entry.quantityController.addListener(_qtyListener);
    widget.entry.notesController.addListener(_notesListener);
  }

  @override
  void dispose() {
    widget.entry.quantityController.removeListener(_qtyListener);
    widget.entry.notesController.removeListener(_notesListener);
    super.dispose();
  }

  String _formatQty(double q) =>
      q == q.truncateToDouble() ? q.toInt().toString() : q.toString();

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final showSlot = widget.showSlotInsteadOfArticle;

    final titleText = showSlot ? entry.slotCode : entry.skuCode;
    final subtitleText =
        showSlot ? (entry.slotDenominacion ?? '') : entry.shortDesc;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(titleText,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13)),
                        ),
                        if (entry.isUnexpected) ...[
                          const SizedBox(width: 6),
                          _UnexpectedChip(),
                        ],
                      ],
                    ),
                    if (subtitleText.isNotEmpty)
                      Text(subtitleText,
                          style: const TextStyle(fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    if (!widget.isBlind && entry.currentQuantity != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Stock actual: ${_formatQty(entry.currentQuantity!)}',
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
                  child: TextField(
                    controller: entry.quantityController,
                    enabled: !widget.readOnly,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: false),
                    decoration: const InputDecoration(
                      labelText: 'Cantidad',
                      isDense: true,
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              _StatusIndicator(entry: entry, controller: widget.controller),
            ],
          ),
          if (!widget.readOnly) ...[
            const SizedBox(height: 2),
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
                  onPressed: () async {
                    await widget.controller
                        .toggleIncluded(entry, !entry.included);
                    if (mounted) setState(() {});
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
          ],
          if (entry.included && entry.showNotes)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: TextField(
                controller: entry.notesController,
                enabled: !widget.readOnly,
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
  }
}

class _StatusIndicator extends StatelessWidget {
  final CountEntry entry;
  final InventoryEntriesController controller;
  const _StatusIndicator({required this.entry, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (entry.saving) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (entry.saveError != null) {
      return Tooltip(
        message: entry.saveError!,
        child: IconButton(
          icon: const Icon(Icons.error_outline, color: Colors.red, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
          onPressed: () => controller.retryPersist(entry),
        ),
      );
    }
    if (entry.remoteId != null) {
      return const Icon(Icons.check_circle_outline,
          size: 16, color: Colors.green);
    }
    return const SizedBox(width: 16);
  }
}

class _UnexpectedChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: Colors.amber.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.add_circle_outline, size: 11, color: Colors.brown),
          SizedBox(width: 3),
          Text('Encontrado',
              style: TextStyle(fontSize: 10, color: Colors.brown)),
        ],
      ),
    );
  }
}
