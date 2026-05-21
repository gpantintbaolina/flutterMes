import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Search picker for articles.
///
/// Queries the generic catalogue endpoint `GET /api/v1/sga/articles/list` with
/// the project's standard `MesDataTablePage` parameters (`isList=true`,
/// `paginate`, `search`, `optimize`). Response shape:
/// `{ data: { data: [ {id, sku_code, short_desc, ...}, ... ] } }`.
///
/// Once an article is selected the input collapses into a confirmation card
/// showing `sku_code` + `short_desc` and a "Cambiar" button to re-open the
/// search. The `taskId` is kept for backwards compatibility with callers but
/// is not used by the request — the catalogue endpoint is task-agnostic.
class ArticleSearchPicker extends StatefulWidget {
  final int taskId;
  final ValueChanged<ArticleSearchResult> onSelected;
  final ArticleSearchResult? selected;
  final String placeholder;

  const ArticleSearchPicker({
    super.key,
    required this.taskId,
    required this.onSelected,
    this.selected,
    this.placeholder = 'Buscar artículo por SKU o descripción…',
  });

  @override
  State<ArticleSearchPicker> createState() => _ArticleSearchPickerState();
}

class ArticleSearchResult {
  final int id;
  final String skuCode;
  final String shortDesc;
  ArticleSearchResult({
    required this.id,
    required this.skuCode,
    required this.shortDesc,
  });

  factory ArticleSearchResult.fromJson(Map<String, dynamic> json) =>
      ArticleSearchResult(
        id: (json['id'] as num).toInt(),
        skuCode: json['sku_code']?.toString() ?? '',
        shortDesc: json['short_desc']?.toString() ?? '',
      );
}

class _ArticleSearchPickerState extends State<ArticleSearchPicker> {
  final TextEditingController _ctrl = TextEditingController();
  Timer? _debounce;
  List<ArticleSearchResult> _results = [];
  bool _loading = false;
  String? _error;
  ArticleSearchResult? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(value));
  }

  String _buildUrl(String query) {
    final encodedSearch = Uri.encodeQueryComponent(query);
    return 'api/v1/sga/articles/list'
        '?isList=true'
        '&search=$encodedSearch'
        '&paginate=20'
        '&optimize=true'
        '&page=1'
        '&uid=articles';
  }

  Future<void> _search(String q) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: _buildUrl(q.trim()),
        loader: false,
      );
      // Paginated payload: { data: { data: [...] } }
      final List rawList;
      if (res is Map && res['data'] is Map) {
        rawList = (res['data']['data'] as List?) ?? [];
      } else if (res is Map && res['data'] is List) {
        rawList = res['data'] as List;
      } else {
        rawList = [];
      }
      final items = rawList
          .map((e) =>
              ArticleSearchResult.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(e)?.toString() ?? 'Error buscando artículos';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _confirmSelection(ArticleSearchResult r) {
    setState(() {
      _selected = r;
      _results = [];
      _ctrl.clear();
      _error = null;
    });
    widget.onSelected(r);
  }

  void _clearSelection() {
    setState(() {
      _selected = null;
      _results = [];
      _ctrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_selected != null) {
      return _SelectedArticleCard(
        article: _selected!,
        onChange: _clearSelection,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _ctrl,
          decoration: InputDecoration(
            labelText: 'Artículo',
            hintText: widget.placeholder,
            isDense: true,
            border: const OutlineInputBorder(),
            suffixIcon: _loading
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : const Icon(Icons.search),
          ),
          onChanged: _onChanged,
          onTap: () {
            if (_results.isEmpty && !_loading) _search('');
          },
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(_error!,
                style: const TextStyle(color: Colors.red, fontSize: 12)),
          ),
        const SizedBox(height: 4),
        if (_results.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: Material(
              elevation: 1,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (context, i) {
                  final r = _results[i];
                  return ListTile(
                    dense: true,
                    title: Text(r.skuCode,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace')),
                    subtitle: Text(r.shortDesc,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => _confirmSelection(r),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _SelectedArticleCard extends StatelessWidget {
  final ArticleSearchResult article;
  final VoidCallback onChange;

  const _SelectedArticleCard({
    required this.article,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child:
                Icon(Icons.inventory_2_outlined, size: 16, color: cs.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(4),
                    border:
                        Border.all(color: cs.primary.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    article.skuCode,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: cs.primary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                if (article.shortDesc.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    article.shortDesc,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          TextButton.icon(
            icon: const Icon(Icons.swap_horiz, size: 16),
            label: const Text('Cambiar',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            onPressed: onChange,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}
