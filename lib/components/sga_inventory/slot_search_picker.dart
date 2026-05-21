import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Search picker for slots restricted to the task's warehouse.
///
/// Fires `GET /v1/sga/inventory-tasks/{taskId}/searchable-slots?q=&limit=` with
/// a 300 ms debounce. Renders a result list with `code · denominacion` and
/// invokes [onSelected] when the operator taps an option.
class SlotSearchPicker extends StatefulWidget {
  final int taskId;
  final ValueChanged<SlotSearchResult> onSelected;
  final SlotSearchResult? selected;
  final String placeholder;

  const SlotSearchPicker({
    super.key,
    required this.taskId,
    required this.onSelected,
    this.selected,
    this.placeholder = 'Buscar slot por código o denominación…',
  });

  @override
  State<SlotSearchPicker> createState() => _SlotSearchPickerState();
}

class SlotSearchResult {
  final int id;
  final String code;
  final String? denominacion;
  final String? dependency;
  SlotSearchResult({
    required this.id,
    required this.code,
    this.denominacion,
    this.dependency,
  });

  factory SlotSearchResult.fromJson(Map<String, dynamic> json) =>
      SlotSearchResult(
        id: (json['id'] as num).toInt(),
        code: json['code']?.toString() ?? '',
        denominacion: json['denominacion']?.toString(),
        dependency: json['dependency']?.toString(),
      );
}

class _SlotSearchPickerState extends State<SlotSearchPicker> {
  final TextEditingController _ctrl = TextEditingController();
  Timer? _debounce;
  List<SlotSearchResult> _results = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.selected != null) {
      _ctrl.text = widget.selected!.code;
    }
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

  Future<void> _search(String q) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = q.trim();
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/inventory-tasks/${widget.taskId}/searchable-slots?limit=50${query.isNotEmpty ? '&q=${Uri.encodeQueryComponent(query)}' : ''}',
        loader: false,
      );
      final dataRaw =
          (res is Map && res['data'] is List) ? res['data'] as List : [];
      final items = dataRaw
          .map((e) =>
              SlotSearchResult.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(e)?.toString() ?? 'Error buscando slots';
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _ctrl,
          decoration: InputDecoration(
            labelText: 'Slot',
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
            constraints: const BoxConstraints(maxHeight: 180),
            child: Material(
              elevation: 1,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (context, i) {
                  final r = _results[i];
                  return ListTile(
                    dense: true,
                    title: Text(r.code,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      [
                        if (r.denominacion != null &&
                            r.denominacion!.isNotEmpty)
                          r.denominacion!,
                        if (r.dependency != null && r.dependency!.isNotEmpty)
                          r.dependency!,
                      ].join(' · '),
                    ),
                    onTap: () {
                      setState(() {
                        _ctrl.text = r.code;
                        _results = [];
                      });
                      widget.onSelected(r);
                    },
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
