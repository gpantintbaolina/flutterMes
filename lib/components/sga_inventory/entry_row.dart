import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/inventory_ui_helpers.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Reusable editable row that renders a single [CountEntry].
///
/// Variant:
/// - [showSlotInsteadOfArticle] = true renders the slot as the primary identity
///   (used by `articles_first` layout, where the parent card is the article
///   header and each row represents the slot where it lives).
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

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final cs = Theme.of(context).colorScheme;
    final showSlot = widget.showSlotInsteadOfArticle;

    final Color borderColor = entry.isUnexpected
        ? Colors.amber.shade300
        : !entry.included
            ? cs.outline.withValues(alpha: 0.25)
            : cs.outline.withValues(alpha: 0.18);

    final Color backgroundColor = entry.isUnexpected
        ? Colors.amber.shade50.withValues(alpha: 0.5)
        : !entry.included
            ? cs.surfaceContainerHighest.withValues(alpha: 0.4)
            : cs.surface;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildIdentity(showSlot, entry)),
                const SizedBox(width: 10),
                if (entry.included)
                  _QuantityField(
                    entry: entry,
                    readOnly: widget.readOnly,
                    controller: widget.controller,
                  )
                else
                  _ExcludedTag(),
              ],
            ),
            // Lo que el servidor ya tiene guardado de este ítem.
            if (entry.remoteId != null && entry.reportedQuantity != null)
              ReportedLine(
                text:
                    'Reportado: ${fmtInventoryQty(entry.reportedQuantity!)} uds',
                at: entry.reportedAt,
                notes: entry.reportedNotes,
              ),
            if (entry.included && entry.showNotes)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: entry.notesController,
                  enabled: !widget.readOnly,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Notas',
                    labelStyle: const TextStyle(fontSize: 12),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6)),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              ),
            if (!widget.readOnly)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    if (!entry.isUnexpected) ...[
                      _TinyAction(
                        icon: entry.included
                            ? Icons.remove_circle_outline
                            : Icons.add_circle_outline,
                        label: entry.included
                            ? 'No cuento este ítem'
                            : 'Volver a contar',
                        onTap: () async {
                          await widget.controller
                              .toggleIncluded(entry, !entry.included);
                          if (mounted) setState(() {});
                        },
                      ),
                    ],
                    if (entry.included) ...[
                      if (!entry.isUnexpected) const SizedBox(width: 14),
                      _TinyAction(
                        icon: entry.showNotes
                            ? Icons.expand_less
                            : Icons.note_add_outlined,
                        label: entry.showNotes ? 'Ocultar notas' : 'Notas',
                        onTap: () =>
                            setState(() => entry.showNotes = !entry.showNotes),
                      ),
                    ],
                    if (entry.isUnexpected) ...[
                      const SizedBox(width: 14),
                      _TinyAction(
                        icon: Icons.delete_outline,
                        label: 'Eliminar',
                        color: Colors.red.shade400,
                        onTap: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Eliminar registro'),
                              content: const Text(
                                  '¿Seguro que quieres eliminar este hallazgo?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(false),
                                  child: const Text('Cancelar'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(true),
                                  style: TextButton.styleFrom(
                                      foregroundColor: Colors.red),
                                  child: const Text('Eliminar'),
                                ),
                              ],
                            ),
                          );
                          if (confirm == true && mounted) {
                            await widget.controller.deleteEntry(entry);
                          }
                        },
                      ),
                    ],
                    const Spacer(),
                    _StatusIndicator(
                        entry: entry, controller: widget.controller),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildIdentity(bool showSlot, CountEntry entry) {
    final cs = Theme.of(context).colorScheme;
    if (showSlot) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SlotBadge(code: entry.slotCode ?? '#${entry.slotId ?? '?'}'),
              if (entry.isUnexpected) ...[
                const SizedBox(width: 6),
                const UnexpectedChip(),
              ],
            ],
          ),
          if ((entry.slotDenominacion ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              entry.slotDenominacion!,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (!widget.isBlind && entry.currentQuantity != null) ...[
            const SizedBox(height: 4),
            StockBadge(quantity: entry.currentQuantity!),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(child: SkuBadge(sku: entry.skuCode)),
            if (entry.isUnexpected) ...[
              const SizedBox(width: 6),
              const UnexpectedChip(),
            ],
          ],
        ),
        if (entry.shortDesc.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            entry.shortDesc,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (!widget.isBlind && entry.currentQuantity != null) ...[
          const SizedBox(height: 4),
          StockBadge(quantity: entry.currentQuantity!),
        ],
      ],
    );
  }
}

class _QuantityField extends StatelessWidget {
  final CountEntry entry;
  final InventoryEntriesController controller;
  final bool readOnly;
  const _QuantityField({
    required this.entry,
    required this.controller,
    required this.readOnly,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 96,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'CANTIDAD',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: cs.outline,
            ),
          ),
          const SizedBox(height: 2),
          TextField(
            controller: entry.quantityController,
            enabled: !readOnly,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: false),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: cs.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    BorderSide(color: cs.outline.withValues(alpha: 0.4)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: cs.primary, width: 1.6),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExcludedTag extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cs.outline.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.block, size: 14, color: cs.outline),
          const SizedBox(width: 4),
          Text(
            'Excluido',
            style: TextStyle(
              fontSize: 11,
              color: cs.outline,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  const _TinyAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: c),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: c,
                  fontWeight: FontWeight.w600,
                )),
          ],
        ),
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
      return const Padding(
        padding: EdgeInsets.only(right: 4),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (entry.saveError != null) {
      return Tooltip(
        message: entry.saveError!,
        child: InkWell(
          onTap: () => controller.retryPersist(entry),
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.error_outline, color: Colors.red, size: 14),
                SizedBox(width: 3),
                Text('Reintentar',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                    )),
              ],
            ),
          ),
        ),
      );
    }
    if (entry.remoteId != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, size: 13, color: Colors.green.shade600),
          const SizedBox(width: 3),
          Text(
            'Guardado',
            style: TextStyle(
              fontSize: 10.5,
              color: Colors.green.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}
