import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/sga_inventory/entry_row.dart';
import 'package:flutter_application_1/components/sga_inventory/inventory_ui_helpers.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_backend/sga_inventory_task.dart';
import 'package:flutter_application_1/services/sga_inventory_entries_controller.dart';

/// Layout for case 4 (`specific` + `specific` + `blind`): two independent
/// lists (slots and articles) plus a primary "Registrar hallazgo" CTA that
/// pairs them with quantity + notes.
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
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      children: [
        _intro(context),
        if (!readOnly)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ElevatedButton.icon(
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Registrar hallazgo (slot + artículo)'),
              onPressed: () => _openFindingDialog(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        SectionTitle(
          title: 'Slots de la tarea',
          icon: Icons.location_on_outlined,
          trailing: '${response.slots.length}',
        ),
        _ReferenceList(
          items: [
            for (final s in response.slots)
              _RefItem(
                title: s.code,
                subtitle: [
                  if ((s.denominacion ?? '').isNotEmpty) s.denominacion!,
                  if ((s.dependency ?? '').isNotEmpty) s.dependency!,
                ].join(' · '),
                icon: Icons.location_on_outlined,
                monospace: true,
              ),
          ],
          emptyMessage: 'No hay slots indicados en esta tarea.',
        ),
        SectionTitle(
          title: 'Artículos de la tarea',
          icon: Icons.inventory_2_outlined,
          trailing: '${response.articles.length}',
        ),
        _ReferenceList(
          items: [
            for (final a in response.articles)
              _RefItem(
                title: a.skuCode,
                subtitle: a.shortDesc,
                icon: Icons.inventory_2_outlined,
                monospace: true,
              ),
          ],
          emptyMessage: 'No hay artículos indicados en esta tarea.',
        ),
        const SectionTitle(
          title: 'Hallazgos registrados',
          icon: Icons.fact_check_outlined,
        ),
        if (findings.isEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: cs.outline.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 18, color: cs.outline),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pulsa "Registrar hallazgo" para emparejar un slot y un artículo con la cantidad encontrada.',
                    style: TextStyle(fontSize: 12.5, color: cs.outline),
                  ),
                ),
              ],
            ),
          )
        else
          for (final entry in findings)
            EntryRow(
              entry: entry,
              controller: controller,
              isBlind: task.isBlind,
              readOnly: readOnly,
            ),
      ],
    );
  }

  Widget _intro(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Empareja los slots y los artículos de la lista declarando '
              'cuánto encontraste de cada artículo en cada slot.',
              style: TextStyle(
                  fontSize: 12.5, color: cs.onPrimaryContainer, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFindingDialog(BuildContext context) async {
    if (response.slots.isEmpty || response.articles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
          'No hay slots o artículos para emparejar en esta tarea.'));
      return;
    }

    WorkOrderSlot? selectedSlot = response.slots.first;
    WorkOrderArticle? selectedArticle = response.articles.first;
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool submitting = false;

    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setLocal) {
          final cs = Theme.of(ctx).colorScheme;
          final viewInsets = MediaQuery.viewInsetsOf(ctx);
          return SafeArea(
            top: false,
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: viewInsets.bottom),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.92,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: cs.outline.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.add_circle_outline,
                                color: cs.onPrimaryContainer, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Registrar hallazgo',
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(
                                  'Empareja un slot y un artículo de las listas de la tarea.',
                                  style: TextStyle(
                                      fontSize: 12, color: cs.outline),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: submitting
                                ? null
                                : () => Navigator.of(ctx).pop(false),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                        height: 1, color: cs.outline.withValues(alpha: 0.15)),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _DialogFieldLabel(
                                icon: Icons.location_on_outlined,
                                label: 'Slot'),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<WorkOrderSlot>(
                              value: selectedSlot,
                              isExpanded: true,
                              decoration: _dialogInput(),
                              items: [
                                for (final s in response.slots)
                                  DropdownMenuItem(
                                    value: s,
                                    child: Text(
                                      [
                                        s.code,
                                        if ((s.denominacion ?? '').isNotEmpty)
                                          s.denominacion!,
                                      ].join(' · '),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) =>
                                  setLocal(() => selectedSlot = v),
                            ),
                            const SizedBox(height: 16),
                            _DialogFieldLabel(
                                icon: Icons.inventory_2_outlined,
                                label: 'Artículo'),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<WorkOrderArticle>(
                              value: selectedArticle,
                              isExpanded: true,
                              decoration: _dialogInput(),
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
                              onChanged: (v) =>
                                  setLocal(() => selectedArticle = v),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _DialogFieldLabel(
                                          icon: Icons.scale_outlined,
                                          label: 'Cantidad'),
                                      const SizedBox(height: 6),
                                      TextField(
                                        controller: qtyCtrl,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(
                                            decimal: true, signed: false),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700),
                                        decoration: _dialogInput(),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 7,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _DialogFieldLabel(
                                          icon: Icons.note_outlined,
                                          label: 'Notas (opcional)'),
                                      const SizedBox(height: 6),
                                      TextField(
                                        controller: notesCtrl,
                                        maxLines: 1,
                                        decoration: _dialogInput(),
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
                    Container(
                      decoration: BoxDecoration(
                        color: cs.surface,
                        border: Border(
                          top: BorderSide(
                              color: cs.outline.withValues(alpha: 0.18)),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: submitting
                                  ? null
                                  : () => Navigator.of(ctx).pop(false),
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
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
                              icon: submitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.check_rounded),
                              label: Text(
                                submitting ? 'Registrando…' : 'Registrar',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: cs.primary,
                                foregroundColor: cs.onPrimary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: submitting
                                  ? null
                                  : () async {
                                      if (selectedSlot == null) {
                                        ScaffoldMessenger.of(ctx).showSnackBar(
                                            snackBarFinalError(
                                                'Selecciona un slot.'));
                                        return;
                                      }
                                      if (selectedArticle == null) {
                                        ScaffoldMessenger.of(ctx).showSnackBar(
                                            snackBarFinalError(
                                                'Selecciona un artículo.'));
                                        return;
                                      }
                                      final qty =
                                          double.tryParse(qtyCtrl.text.trim());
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
                                        slotDenominacion:
                                            selectedSlot!.denominacion,
                                        slotDependency:
                                            selectedSlot!.dependency,
                                        articleId: selectedArticle!.id,
                                        skuCode: selectedArticle!.skuCode,
                                        shortDesc: selectedArticle!.shortDesc,
                                        quantity: qty,
                                        notes: notesCtrl.text.trim().isEmpty
                                            ? null
                                            : notesCtrl.text.trim(),
                                      );
                                      if (ctx.mounted) {
                                        Navigator.of(ctx).pop(true);
                                      }
                                    },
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
        });
      },
    );

    qtyCtrl.dispose();
    notesCtrl.dispose();
  }

  InputDecoration _dialogInput() {
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }
}

class _RefItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool monospace;
  _RefItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.monospace = false,
  });
}

class _ReferenceList extends StatelessWidget {
  final List<_RefItem> items;
  final String emptyMessage;
  const _ReferenceList({required this.items, required this.emptyMessage});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          emptyMessage,
          style: TextStyle(fontSize: 12, color: cs.outline),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            ListTile(
              dense: true,
              minLeadingWidth: 24,
              leading: Icon(items[i].icon, size: 18, color: cs.primary),
              title: Text(
                items[i].title,
                style: TextStyle(
                  fontFamily: items[i].monospace ? 'monospace' : null,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: items[i].monospace ? 0.2 : 0,
                ),
              ),
              subtitle: items[i].subtitle.isNotEmpty
                  ? Text(
                      items[i].subtitle,
                      style: const TextStyle(fontSize: 11.5),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    )
                  : null,
            ),
            if (i < items.length - 1)
              Divider(
                height: 1,
                indent: 12,
                endIndent: 12,
                color: cs.outline.withValues(alpha: 0.12),
              ),
          ],
        ],
      ),
    );
  }
}

class _DialogFieldLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  const _DialogFieldLabel({required this.icon, required this.label});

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
          ),
        ),
      ],
    );
  }
}
