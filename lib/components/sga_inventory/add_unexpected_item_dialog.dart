import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/article_search_picker.dart';
import 'package:flutter_application_1/components/sga_inventory/slot_search_picker.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Bottom sheet triggered by the floating "Añadir artículo encontrado" action
/// and by the per-slot / per-article contextual buttons.
///
/// Bottom-sheet style chosen over a centered dialog because the trigger is a
/// floating action button at the bottom of the screen — keeping the gesture
/// distance short improves mobile usability.
class AddUnexpectedItemDialog extends StatefulWidget {
  final int taskId;
  final InventoryEntriesController controller;
  final SlotSearchResult? preselectedSlot;
  final ArticleSearchResult? preselectedArticle;

  const AddUnexpectedItemDialog({
    super.key,
    required this.taskId,
    required this.controller,
    this.preselectedSlot,
    this.preselectedArticle,
  });

  static Future<bool?> show(
    BuildContext context, {
    required int taskId,
    required InventoryEntriesController controller,
    SlotSearchResult? preselectedSlot,
    ArticleSearchResult? preselectedArticle,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddUnexpectedItemDialog(
        taskId: taskId,
        controller: controller,
        preselectedSlot: preselectedSlot,
        preselectedArticle: preselectedArticle,
      ),
    );
  }

  @override
  State<AddUnexpectedItemDialog> createState() =>
      _AddUnexpectedItemDialogState();
}

class _AddUnexpectedItemDialogState extends State<AddUnexpectedItemDialog> {
  SlotSearchResult? _slot;
  ArticleSearchResult? _article;
  final TextEditingController _qtyCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _slot = widget.preselectedSlot;
    _article = widget.preselectedArticle;
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final qtyText = _qtyCtrl.text.trim();
    final qty = double.tryParse(qtyText);
    if (_slot == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Selecciona un slot.'));
      return;
    }
    if (_article == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Selecciona un artículo.'));
      return;
    }
    if (qty == null || qty < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('Cantidad inválida. Debe ser un número >= 0.'));
      return;
    }

    setState(() => _submitting = true);
    final notes = _notesCtrl.text.trim();
    await widget.controller.registerUnexpected(
      slotId: _slot!.id,
      slotCode: _slot!.code,
      slotDenominacion: _slot!.denominacion,
      slotDependency: _slot!.dependency,
      articleId: _article!.id,
      skuCode: _article!.skuCode,
      shortDesc: _article!.shortDesc,
      quantity: qty,
      notes: notes.isEmpty ? null : notes,
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lockedSlot = widget.preselectedSlot != null;
    final lockedArticle = widget.preselectedArticle != null;
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.92,
          ),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.outline.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.add_location_alt_outlined,
                        color: Colors.brown, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Añadir artículo encontrado',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          'Registra un par (slot, artículo) fuera de la planificación.',
                          style: TextStyle(fontSize: 12, color: cs.outline),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: cs.outline.withValues(alpha: 0.15)),
            // Scrollable body
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SectionLabel(
                        icon: Icons.location_on_outlined, label: 'Slot'),
                    const SizedBox(height: 6),
                    if (lockedSlot)
                      _LockedField(
                        text:
                            '${widget.preselectedSlot!.code}${widget.preselectedSlot!.denominacion != null ? ' · ${widget.preselectedSlot!.denominacion}' : ''}',
                      )
                    else
                      SlotSearchPicker(
                        taskId: widget.taskId,
                        selected: _slot,
                        onSelected: (s) => setState(() => _slot = s),
                      ),
                    const SizedBox(height: 16),
                    _SectionLabel(
                        icon: Icons.inventory_2_outlined, label: 'Artículo'),
                    const SizedBox(height: 6),
                    if (lockedArticle)
                      _LockedField(
                        text:
                            '${widget.preselectedArticle!.skuCode} · ${widget.preselectedArticle!.shortDesc}',
                      )
                    else
                      ArticleSearchPicker(
                        taskId: widget.taskId,
                        selected: _article,
                        onSelected: (a) => setState(() => _article = a),
                      ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel(
                                  icon: Icons.scale_outlined,
                                  label: 'Cantidad'),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _qtyCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true, signed: false),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700),
                                decoration: _inputStyle(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 7,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel(
                                  icon: Icons.note_outlined,
                                  label: 'Notas (opcional)'),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _notesCtrl,
                                maxLines: 1,
                                decoration: _inputStyle(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Sticky action bar
            Container(
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(
                  top: BorderSide(color: cs.outline.withValues(alpha: 0.18)),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _submitting ? null : _confirm,
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(
                        _submitting ? 'Registrando…' : 'Registrar',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: cs.primary,
                        foregroundColor: cs.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  InputDecoration _inputStyle() {
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  const _SectionLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 14, color: cs.primary),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: cs.onSurfaceVariant,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}

class _LockedField extends StatelessWidget {
  final String text;
  const _LockedField({required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outline.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 14, color: cs.outline),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 13),
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
