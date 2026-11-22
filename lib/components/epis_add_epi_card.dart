/// Bloque "Añadir EPI" de los formularios de solicitud (individual y
/// grupal), igual que la web: categoría → denominación → variación →
/// cantidad. El EPI concreto sale de `episByParameters/episByUser` (la web
/// usa el primero).
///
/// Para precargar desde fuera (p. ej. el catálogo del puesto), usa una
/// `GlobalKey<EpisAddEpiCardState>` y llama a [EpisAddEpiCardState.preset].
library;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/epis_picker_sheet.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// EPI elegido en el bloque, listo para añadir a la solicitud.
class EpisAddedEpi {
  /// `epis_by_parameters` (el `epi_id` que espera el backend).
  final Map<String, dynamic> concrete;

  /// EPI genérico (`epis_epis`), para la foto.
  final Map<String, dynamic>? generic;
  final int quantity;
  final String comment;

  const EpisAddedEpi({
    required this.concrete,
    required this.generic,
    required this.quantity,
    this.comment = '',
  });

  int get epiId => EpisRequestLogic.toInt(concrete['id'])!;
  String get name => EpisRequestLogic.concreteEpiName(concrete);
}

class EpisAddEpiCard extends StatefulWidget {
  /// URL base del tenant (con `/` final) para las fotos.
  final String tenantBase;

  /// Pide un comentario por línea (solicitud grupal).
  final bool withComment;

  /// `true` si el EPI ya está en la solicitud (no se añade y se avisa).
  final bool Function(int epiId) isAlreadyAdded;
  final void Function(EpisAddedEpi epi) onAdd;

  const EpisAddEpiCard({
    super.key,
    required this.tenantBase,
    required this.isAlreadyAdded,
    required this.onAdd,
    this.withComment = false,
  });

  @override
  State<EpisAddEpiCard> createState() => EpisAddEpiCardState();
}

class EpisAddEpiCardState extends State<EpisAddEpiCard> {
  List<Map<String, dynamic>> _categories = [];
  bool _loadingCategories = false;
  Map<String, dynamic>? _category;
  List<Map<String, dynamic>> _genericEpis = [];
  bool _loadingGeneric = false;
  Map<String, dynamic>? _genericEpi;
  List<Map<String, dynamic>> _variations = [];
  bool _loadingVariations = false;
  Map<String, dynamic>? _variation;
  Map<String, dynamic>? _concreteEpi;
  bool _loadingConcrete = false;
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _commentCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _qtyCtrl.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchCategories());
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<dynamic> _get(String url) => GetHttpClientCustom()
      .getDio(context: context, urlPath: url, loader: false);

  Future<void> _fetchCategories() async {
    setState(() => _loadingCategories = true);
    try {
      final res = await _get('api/v1/personal/epis/category/list');
      if (mounted) {
        setState(() => _categories = EpisRequestLogic.parseList(res));
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  Future<void> _fetchGenericEpis() async {
    setState(() {
      _loadingGeneric = true;
      _genericEpis = [];
    });
    try {
      final res = await _get(
          'api/v1/personal/epis/epis/list?category_id=${_category!['id']}');
      if (mounted) {
        setState(() => _genericEpis = EpisRequestLogic.parseList(res));
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingGeneric = false);
    }
  }

  Future<void> _fetchVariations() async {
    setState(() {
      _loadingVariations = true;
      _variations = [];
    });
    try {
      final res = await _get('api/v1/personal/epis/variation/list'
          '?type_id=${_category!['id']}&epi_id=${_genericEpi!['id']}');
      if (!mounted) return;
      final list = EpisRequestLogic.parseList(res);
      setState(() => _variations = list);
      // Una sola variación: se elige sola.
      if (list.length == 1) _selectVariation(list.first);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingVariations = false);
    }
  }

  Future<void> _fetchConcrete() async {
    setState(() {
      _loadingConcrete = true;
      _concreteEpi = null;
    });
    try {
      final res = await _get('api/v1/personal/episByParameters/episByUser'
          '?type_id=${_category!['id']}&epi_id=${_genericEpi!['id']}'
          '&variation_id=${_variation!['id']}');
      final list = EpisRequestLogic.parseList(res);
      if (mounted) {
        setState(() => _concreteEpi = list.isEmpty ? null : list.first);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingConcrete = false);
    }
  }

  void _selectCategory(Map<String, dynamic> c) {
    setState(() {
      _category = c;
      _genericEpi = null;
      _variations = [];
      _variation = null;
      _concreteEpi = null;
    });
    _fetchGenericEpis();
  }

  void _selectGeneric(Map<String, dynamic> e) {
    setState(() {
      _genericEpi = e;
      _variation = null;
      _concreteEpi = null;
    });
    _fetchVariations();
  }

  void _selectVariation(Map<String, dynamic> v) {
    setState(() => _variation = v);
    _fetchConcrete();
  }

  /// Precarga categoría y denominación (desde el catálogo del puesto) y
  /// hace visible el bloque.
  Future<void> preset(Map<String, dynamic> epi) async {
    final catId = EpisRequestLogic.toInt(epi['category_id'] ??
        (epi['category'] is Map ? epi['category']['id'] : null));
    if (catId == null) return;
    final cat = _categories.firstWhere(
        (c) => EpisRequestLogic.toInt(c['id']) == catId,
        orElse: () => epi['category'] is Map
            ? Map<String, dynamic>.from(epi['category'])
            : {'id': catId, 'name': 'Categoría'});
    setState(() {
      _category = cat;
      _genericEpi = epi;
      _variation = null;
      _concreteEpi = null;
      _genericEpis = [];
    });
    _fetchGenericEpis();
    await _fetchVariations();
    if (mounted) {
      Scrollable.ensureVisible(context,
          duration: const Duration(milliseconds: 350));
    }
  }

  Future<void> _pickCategory() async {
    final picked = await EpisPickerSheet.show(
      context,
      title: 'Categoría',
      icon: Icons.category_outlined,
      selected: _category?['id'],
      options: _categories
          .map((c) => EpisPickerOption(
              value: c['id'], title: c['name']?.toString() ?? ''))
          .toList(),
    );
    if (picked == null) return;
    _selectCategory(_categories
        .firstWhere((c) => c['id'].toString() == picked.value.toString()));
  }

  Future<void> _pickGeneric() async {
    final picked = await EpisPickerSheet.show(
      context,
      title: 'Denominación',
      icon: Icons.health_and_safety_outlined,
      searchHint: 'Buscar EPI',
      showImages: true,
      selected: _genericEpi?['id'],
      options: _genericEpis
          .map((e) => EpisPickerOption(
                value: e['id'],
                title: e['name_epis']?.toString() ?? '',
                subtitle: [e['brand'], e['model']]
                    .where((s) => s != null && '$s'.trim().isNotEmpty)
                    .join(' · '),
                imageUrl:
                    EpisRequestLogic.fileUrl(e['photo'], widget.tenantBase),
              ))
          .toList(),
    );
    if (picked == null) return;
    _selectGeneric(_genericEpis
        .firstWhere((e) => e['id'].toString() == picked.value.toString()));
  }

  Future<void> _pickVariation() async {
    final picked = await EpisPickerSheet.show(
      context,
      title: 'Variación',
      icon: Icons.straighten,
      selected: _variation?['id'],
      options: _variations
          .map((v) => EpisPickerOption(
                value: v['id'],
                title: EpisRequestLogic.variationLabel(v),
                subtitle:
                    v['type'] is Map ? v['type']['name']?.toString() : null,
              ))
          .toList(),
    );
    if (picked == null) return;
    _selectVariation(_variations
        .firstWhere((v) => v['id'].toString() == picked.value.toString()));
  }

  bool get _canAdd =>
      _concreteEpi != null &&
      !_loadingConcrete &&
      EpisRequestLogic.validateQuantity(_qtyCtrl.text) == null;

  void _add() {
    if (!_canAdd) return;
    final added = EpisAddedEpi(
      concrete: _concreteEpi!,
      generic: _genericEpi,
      quantity: int.parse(_qtyCtrl.text.trim()),
      comment: _commentCtrl.text.trim(),
    );
    if (widget.isAlreadyAdded(added.epiId)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Este EPI ya está en la solicitud. '
              'Cambia la cantidad en la lista.')));
      return;
    }
    widget.onAdd(added);
    setState(() {
      _category = null;
      _genericEpis = [];
      _genericEpi = null;
      _variations = [];
      _variation = null;
      _concreteEpi = null;
      _qtyCtrl.text = '1';
      _commentCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final qtyError = EpisRequestLogic.validateQuantity(_qtyCtrl.text);
    final noConcrete =
        _variation != null && !_loadingConcrete && _concreteEpi == null;

    return EpisSectionCard(
      title: 'Añadir EPI',
      icon: Icons.add_box_outlined,
      children: [
        EpisPickerField(
          label: 'Categoría',
          required: true,
          value: _category?['name']?.toString(),
          loading: _loadingCategories,
          onTap: _categories.isEmpty ? null : _pickCategory,
        ),
        const SizedBox(height: 12),
        EpisPickerField(
          label: 'Denominación',
          required: true,
          value: _genericEpi == null
              ? null
              : EpisRequestLogic.genericEpiLabel(_genericEpi!),
          loading: _loadingGeneric,
          leading: _genericEpi == null
              ? null
              : EpisThumb(
                  url: EpisRequestLogic.fileUrl(
                      _genericEpi!['photo'], widget.tenantBase),
                  size: 36),
          helper: _category != null && !_loadingGeneric && _genericEpis.isEmpty
              ? 'No hay EPIs de esta categoría para tu puesto'
              : null,
          onTap:
              _category == null || _genericEpis.isEmpty ? null : _pickGeneric,
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: EpisPickerField(
                label: 'Variación',
                required: true,
                value: _variation == null
                    ? null
                    : EpisRequestLogic.variationLabel(_variation!),
                loading: _loadingVariations,
                onTap: _genericEpi == null || _variations.isEmpty
                    ? null
                    : _pickVariation,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: _qtyField(primary, qtyError)),
          ],
        ),
        if (noConcrete)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('No hay un EPI disponible para esta variación.',
                style: TextStyle(fontSize: 12, color: Colors.red.shade700)),
          ),
        if (widget.withComment) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _commentCtrl,
            decoration: InputDecoration(
              labelText: 'Comentario (opcional)',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              isDense: true,
            ),
          ),
        ],
        const SizedBox(height: 14),
        EpisPrimaryButton(
          label: 'Añadir a la solicitud',
          icon: Icons.add_shopping_cart,
          loading: _loadingConcrete,
          onPressed: _canAdd ? _add : null,
        ),
      ],
    );
  }

  Widget _qtyField(Color primary, String? error) {
    void bump(int d) {
      final n = (int.tryParse(_qtyCtrl.text.trim()) ?? 0) + d;
      if (n >= 1 && n <= 999) _qtyCtrl.text = '$n';
    }

    return TextField(
      controller: _qtyCtrl,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      decoration: InputDecoration(
        labelText: 'Cantidad *',
        errorText: _qtyCtrl.text.isEmpty ? null : error,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        prefixIcon: IconButton(
            icon: const Icon(Icons.remove, size: 18),
            onPressed: () => bump(-1)),
        suffixIcon: IconButton(
            icon: Icon(Icons.add, size: 18, color: primary),
            onPressed: () => bump(1)),
      ),
    );
  }
}

/// Línea del carrito de una solicitud: foto, nombre, extra, cantidad y quitar.
class EpisCartLine extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final String? subtitle;
  final int quantity;
  final ValueChanged<int> onQuantity;
  final VoidCallback onRemove;

  const EpisCartLine({
    super.key,
    required this.name,
    required this.quantity,
    required this.onQuantity,
    required this.onRemove,
    this.photoUrl,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          EpisThumb(url: photoUrl, size: 48),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5, color: Colors.grey.shade600)),
              ],
            ),
          ),
          EpisMiniStepper(value: quantity, onChanged: onQuantity),
          IconButton(
            tooltip: 'Quitar',
            icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

/// Estado vacío del carrito.
class EpisEmptyCart extends StatelessWidget {
  const EpisEmptyCart({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Icon(Icons.shopping_basket_outlined,
                size: 36, color: Colors.grey.shade400),
            const SizedBox(height: 6),
            Text('Aún no has añadido EPIs',
                style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
}

/// Paso de cantidad compacto (− n +) para las líneas del carrito.
class EpisMiniStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  const EpisMiniStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    Widget btn(IconData i, VoidCallback? f) => InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(i,
                size: 16, color: f == null ? Colors.grey.shade400 : primary),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove, value > min ? () => onChanged(value - 1) : null),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('$value',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          btn(Icons.add, value < max ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}
