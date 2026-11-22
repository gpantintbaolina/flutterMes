/// Hoja de selección con buscador para la solicitud de EPIs (responsable,
/// categoría, denominación y variación). Mismo estilo que
/// `SgaSlotsPickerSheet`: título, buscador y lista; filtra en cliente.
library;

import 'package:flutter/material.dart';

class EpisPickerOption {
  final dynamic value;
  final String title;
  final String? subtitle;

  /// Miniatura opcional (foto del EPI).
  final String? imageUrl;

  const EpisPickerOption({
    required this.value,
    required this.title,
    this.subtitle,
    this.imageUrl,
  });
}

class EpisPickerSheet extends StatefulWidget {
  final String title;
  final List<EpisPickerOption> options;
  final dynamic selected;
  final String searchHint;
  final IconData icon;
  final bool showImages;

  const EpisPickerSheet({
    super.key,
    required this.title,
    required this.options,
    this.selected,
    this.searchHint = 'Buscar',
    this.icon = Icons.list_alt,
    this.showImages = false,
  });

  /// Abre la hoja y devuelve la opción elegida (o `null`).
  static Future<EpisPickerOption?> show(
    BuildContext context, {
    required String title,
    required List<EpisPickerOption> options,
    dynamic selected,
    String searchHint = 'Buscar',
    IconData icon = Icons.list_alt,
    bool showImages = false,
  }) {
    return showModalBottomSheet<EpisPickerOption>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => EpisPickerSheet(
        title: title,
        options: options,
        selected: selected,
        searchHint: searchHint,
        icon: icon,
        showImages: showImages,
      ),
    );
  }

  @override
  State<EpisPickerSheet> createState() => _EpisPickerSheetState();
}

class _EpisPickerSheetState extends State<EpisPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<EpisPickerOption> get _visible {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return widget.options;
    return widget.options
        .where((o) =>
            o.title.toLowerCase().contains(q) ||
            (o.subtitle?.toLowerCase().contains(q) ?? false))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final items = _visible;

    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                child: Row(
                  children: [
                    Icon(widget.icon, color: primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(widget.title,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              if (widget.options.length > 6)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: widget.searchHint,
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 14),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              const Divider(height: 1),
              Flexible(
                child: items.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text('Sin resultados',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade600)),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: items.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: Colors.grey.shade200),
                        itemBuilder: (_, i) => _buildItem(items[i], primary),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItem(EpisPickerOption o, Color primary) {
    final selected = widget.selected != null &&
        widget.selected.toString() == o.value.toString();
    return ListTile(
      onTap: () => Navigator.of(context).pop(o),
      selected: selected,
      selectedTileColor: primary.withValues(alpha: 0.06),
      leading: widget.showImages ? EpisThumb(url: o.imageUrl, size: 52) : null,
      title: Text(o.title,
          style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
      subtitle: o.subtitle == null || o.subtitle!.isEmpty
          ? null
          : Text(o.subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      trailing: selected ? Icon(Icons.check_circle, color: primary) : null,
    );
  }
}

/// Miniatura cuadrada del EPI con placeholder si no hay foto o falla.
class EpisThumb extends StatelessWidget {
  final String? url;
  final double size;

  const EpisThumb({super.key, required this.url, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(Icons.health_and_safety_outlined,
        size: size * 0.5, color: Colors.grey.shade400);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? placeholder
          : Image.network(
              url!,
              fit: BoxFit.contain,
              cacheWidth: (size * 3).round(),
              errorBuilder: (_, __, ___) => placeholder,
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : const Center(
                      child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))),
            ),
    );
  }
}
