import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/article_search_picker.dart';
import 'package:flutter_application_1/components/sga_inventory/slot_search_picker.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Modal triggered by the floating "Añadir artículo encontrado" action.
///
/// Lets the operator search a slot and an article, declare a quantity and
/// optional notes, then persists the entry via [InventoryEntriesController.
/// registerUnexpected].
///
/// Accepts optional pre-selections for the contextual buttons inside
/// `slots_first` (slot fixed) and `articles_first` (article fixed) layouts.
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
    return showDialog<bool>(
      context: context,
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
    final lockedSlot = widget.preselectedSlot != null;
    final lockedArticle = widget.preselectedArticle != null;

    return AlertDialog(
      title: const Text('Añadir artículo encontrado'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (lockedSlot)
                _LockedRow(
                  label: 'Slot',
                  value:
                      '${widget.preselectedSlot!.code}${widget.preselectedSlot!.denominacion != null ? ' · ${widget.preselectedSlot!.denominacion}' : ''}',
                )
              else
                SlotSearchPicker(
                  taskId: widget.taskId,
                  selected: _slot,
                  onSelected: (s) => setState(() => _slot = s),
                ),
              const SizedBox(height: 12),
              if (lockedArticle)
                _LockedRow(
                  label: 'Artículo',
                  value:
                      '${widget.preselectedArticle!.skuCode} · ${widget.preselectedArticle!.shortDesc}',
                )
              else
                ArticleSearchPicker(
                  taskId: widget.taskId,
                  selected: _article,
                  onSelected: (a) => setState(() => _article = a),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: false),
                decoration: const InputDecoration(
                  labelText: 'Cantidad',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: _submitting ? null : _confirm,
          icon: _submitting
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check),
          label: const Text('Confirmar'),
        ),
      ],
    );
  }
}

class _LockedRow extends StatelessWidget {
  final String label;
  final String value;
  const _LockedRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline,
              size: 14, color: Theme.of(context).colorScheme.outline),
          const SizedBox(width: 6),
          Text('$label: ',
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          Expanded(
            child: Text(value,
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
