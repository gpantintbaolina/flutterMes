import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/entry_row.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Layout for case 4 (`specific` + `specific` + `blind`): two independent
/// lists (slots and articles) plus a "Registrar hallazgo" button that picks
/// one of each from in-memory dropdowns.
///
/// Recorded findings are rendered below as cards.
class PairsLayout extends StatelessWidget {
  final WorkOrderResponse response;
  final InventoryEntriesController controller;

  const PairsLayout({
    super.key,
    required this.response,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final task = response.task;
    final readOnly = task.isSubmitted;
    final findings = controller.entriesList;

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        _sectionHeader(context, 'Slots indicados (${response.slots.length})'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final slot in response.slots)
              Chip(
                avatar: const Icon(Icons.location_on_outlined, size: 14),
                label: Text(
                  [
                    slot.code,
                    if (slot.denominacion != null &&
                        slot.denominacion!.isNotEmpty)
                      slot.denominacion!,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _sectionHeader(
            context, 'Artículos indicados (${response.articles.length})'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final art in response.articles)
              Chip(
                avatar: const Icon(Icons.inventory_2_outlined, size: 14),
                label: Text(
                  '${art.skuCode}${art.shortDesc.isNotEmpty ? ' · ${art.shortDesc}' : ''}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (!readOnly)
          Center(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Registrar hallazgo'),
              onPressed: () => _openFindingDialog(context),
            ),
          ),
        const SizedBox(height: 16),
        _sectionHeader(context, 'Hallazgos registrados (${findings.length})'),
        if (findings.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Aún no has registrado ningún hallazgo.',
                style: TextStyle(fontStyle: FontStyle.italic)),
          )
        else
          for (final entry in findings)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: EntryRow(
                entry: entry,
                controller: controller,
                isBlind: task.isBlind,
                readOnly: readOnly,
              ),
            ),
      ],
    );
  }

  Widget _sectionHeader(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4),
      child: Text(text,
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary)),
    );
  }

  Future<void> _openFindingDialog(BuildContext context) async {
    WorkOrderSlot? selectedSlot =
        response.slots.isNotEmpty ? response.slots.first : null;
    WorkOrderArticle? selectedArticle =
        response.articles.isNotEmpty ? response.articles.first : null;
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool submitting = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setLocal) {
          return AlertDialog(
            title: const Text('Registrar hallazgo'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<WorkOrderSlot>(
                      value: selectedSlot,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Slot',
                          border: OutlineInputBorder(),
                          isDense: true),
                      items: [
                        for (final s in response.slots)
                          DropdownMenuItem(
                            value: s,
                            child: Text(
                              [
                                s.code,
                                if (s.denominacion != null &&
                                    s.denominacion!.isNotEmpty)
                                  s.denominacion!,
                              ].join(' · '),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setLocal(() => selectedSlot = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<WorkOrderArticle>(
                      value: selectedArticle,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Artículo',
                          border: OutlineInputBorder(),
                          isDense: true),
                      items: [
                        for (final a in response.articles)
                          DropdownMenuItem(
                            value: a,
                            child: Text(
                              '${a.skuCode}${a.shortDesc.isNotEmpty ? ' · ${a.shortDesc}' : ''}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setLocal(() => selectedArticle = v),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: qtyCtrl,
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
                      controller: notesCtrl,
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
                    submitting ? null : () => Navigator.of(ctx).pop(false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: submitting
                    ? null
                    : () async {
                        if (selectedSlot == null) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                              snackBarFinalError('Selecciona un slot.'));
                          return;
                        }
                        if (selectedArticle == null) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                              snackBarFinalError('Selecciona un artículo.'));
                          return;
                        }
                        final qty = double.tryParse(qtyCtrl.text.trim());
                        if (qty == null || qty < 0) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                              snackBarFinalError(
                                  'Cantidad inválida. Debe ser un número >= 0.'));
                          return;
                        }
                        setLocal(() => submitting = true);
                        await controller.registerUnexpected(
                          slotId: selectedSlot!.id,
                          slotCode: selectedSlot!.code,
                          slotDenominacion: selectedSlot!.denominacion,
                          slotDependency: selectedSlot!.dependency,
                          articleId: selectedArticle!.id,
                          skuCode: selectedArticle!.skuCode,
                          shortDesc: selectedArticle!.shortDesc,
                          quantity: qty,
                          notes: notesCtrl.text.trim().isEmpty
                              ? null
                              : notesCtrl.text.trim(),
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      },
                child: const Text('Confirmar'),
              ),
            ],
          );
        });
      },
    );

    qtyCtrl.dispose();
    notesCtrl.dispose();
    // saved is true if the dialog persisted a finding.
    // The controller notifies listeners on its own, so the layout will rebuild.
    // ignore: unused_local_variable
    final _ = saved;
  }
}
