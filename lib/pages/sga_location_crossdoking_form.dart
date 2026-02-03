import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaLocationCrossDockingForm extends StatefulWidget {
  final int? idForm;

  const SgaLocationCrossDockingForm({
    super.key,
    this.idForm,
  });

  @override
  State<SgaLocationCrossDockingForm> createState() =>
      _SgaLocationCrossDockingFormState();
}

class _SgaLocationCrossDockingFormState
    extends State<SgaLocationCrossDockingForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _loadingOptions = false;
  // Selector desde API
  List<dynamic> _apiOptions = [];
  dynamic _selectedOption;

  // List articles desde API
  List<dynamic> _apiOptionsArticles = [];
  List<dynamic> _apiArticleFromAlbaranAll = [];
  List<dynamic> _apiArticleFromAlbaran = [];
  List<int> warehousesBlackList = [];

  // Selecciones de artículos (ids)
  Set<dynamic> _selectedArticleIds = <dynamic>{};
  bool _showAllArticles = false;
  static const int _maxArticleChipsCollapsed = 10;

  // Controles de cantidad por artículo
  final Map<dynamic, TextEditingController> _articleQtyCtrls = {};

  // Campos de formulario
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _dateTimeController = TextEditingController();

  // Buscar por albarán
  final TextEditingController _searchAlbaranController =
      TextEditingController();
  Timer? _albaranDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchOptions();
    });
  }

  @override
  void dispose() {
    _albaranDebounce?.cancel();
    _qtyController.dispose();
    _plateController.dispose();
    _dateTimeController.dispose();
    _searchAlbaranController.dispose();
    for (final c in _articleQtyCtrls.values) {
      c.dispose();
    }
    _articleQtyCtrls.clear();
    super.dispose();
  }

  Future<void> _fetchOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list', // ajustar si aplica
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      setState(() {
        _apiOptions = data;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar las opciones'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  Future<void> _fetchOptionsArticles(String query) async {
    setState(() => _loadingOptions = true);
    // 'api/v1/sga/locationsv2'
    try {
      final Map res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/locationsv2/albaran/${query.trim()}', // ajustar si aplica
      );
      res['data'].forEach((el) {
        el['article']['id_reception'] = el['id'];
      });
      final data = res['data'] is List
          ? (res['data'] as List)
              .map((el) {
                final art = (el as Map)['article'] as Map?;
                return {
                  'id': art?['id'],
                  'short_desc': art?['short_desc'],
                  'id_albaran': (el as Map)['id_albaran'],
                  'saved': (el as Map)['saved'],
                };
              })
              .where((el) => el['saved'] != 0)
              .toList()
          : [];
      final dataAlbaran = res['data'] is List ? res['data'] : [];
      setState(() {
        _apiArticleFromAlbaranAll = dataAlbaran;
        _apiOptionsArticles = data;
        _showAllArticles = false;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar las opciones'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  void _onAlbaranChanged(String v) {
    _albaranDebounce?.cancel();
    _albaranDebounce = Timer(const Duration(seconds: 2), () {
      _handleAlbaranSearch(v.trim());
    });
  }

  void _handleAlbaranSearch(String query) {
    _fetchOptionsArticles(query);
    // Llama aquí a la función deseada usando "query"
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    return opts.where((o) => !warehousesBlackList.contains(o['id'])).map((o) {
      if (o is Map) {
        final val = o['id'] ?? o['value'] ?? o['code'] ?? o;
        final label =
            (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
                .toString();
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
  }

  String? _plateValidator(String? v) {
    if (v == null || v.trim().isEmpty) return 'Requerido';
    return null;
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null) return;
    final dt =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    String two(int n) => n.toString().padLeft(2, '0');
    _dateTimeController.text =
        '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
    if (mounted) setState(() {});
  }

  bool get _canSubmit {
    return _selectedOption != null &&
        // _plateValidator(_plateController.text) == null &&
        _apiArticleFromAlbaran.isNotEmpty;
  }

  handleSubmit() async {
    // Lógica para enviar el formulario

    final FormData form = FormData.fromMap({
      'id_warehouse_to': _selectedOption,
      'vehicle_plate': _plateController.text.trim(),
      'datetime': _dateTimeController.text.trim(),
      'articles': _apiArticleFromAlbaran
          .map((e) => {
                'id': ((e as Map)['article'] as Map?)?['id'],
                'saved': (e as Map)['saved'],
                'quantity': (e as Map)['quantity'] ?? 0,
                'reception_id': (e as Map)['id'],
              })
          .toList(),
      'status_id': 1,
      'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
    });
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/transfers/create/crossdocking', // ajustar si aplica
        jsonData: form,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Formulario enviado correctamente'),
        );
        Navigator.of(context).pop(); // Volver a la pantalla anterior
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        TextFieldComponent(
          label: 'Buscar por albarán',
          controller: _searchAlbaranController,
          onChanged: _onAlbaranChanged,
          prefixIcon: const Icon(Icons.search),
        ),
        const SizedBox(height: 12),
        if (_apiOptionsArticles.isNotEmpty) ...[
          Row(
            children: [
              TextButton(
                onPressed: () {
                  final keysCurrent = _apiOptionsArticles
                      .map((e) =>
                          '${(e as Map)['id_albaran']}-${(e as Map)['id']}')
                      .toSet();
                  final allSelected = keysCurrent.isNotEmpty &&
                      keysCurrent.every((k) => _selectedArticleIds.contains(k));
                  setState(() {
                    if (allSelected) {
                      for (final k in keysCurrent) {
                        _selectedArticleIds.remove(k);
                        _articleQtyCtrls.remove(k)?.dispose();
                      }
                      _apiArticleFromAlbaran.removeWhere((el) {
                        final m = el as Map;
                        final art = (m['article'] as Map?) ?? {};
                        final key = '${m['id_albaran']}-${art['id']}';
                        return keysCurrent.contains(key);
                      });
                    } else {
                      for (final el in _apiArticleFromAlbaranAll) {
                        final m = el as Map;
                        final art = (m['article'] as Map?) ?? {};
                        final key = '${m['id_albaran']}-${art['id']}';
                        if (!keysCurrent.contains(key)) continue;
                        if (_selectedArticleIds.contains(key)) continue;
                        _selectedArticleIds.add(key);
                        final saved = m['saved'] ?? 0;
                        final q = saved is int
                            ? saved
                            : int.tryParse(saved.toString()) ?? 0;
                        m['quantity'] = q;
                        _apiArticleFromAlbaran.add(m);
                        _articleQtyCtrls[key] =
                            TextEditingController(text: q.toString());
                      }
                    }
                  });
                },
                child: Text((() {
                  final keysCurrent = _apiOptionsArticles
                      .map((e) =>
                          '${(e as Map)['id_albaran']}-${(e as Map)['id']}')
                      .toSet();
                  final allSelected = keysCurrent.isNotEmpty &&
                      keysCurrent.every((k) => _selectedArticleIds.contains(k));
                  return allSelected
                      ? 'Deseleccionar todo'
                      : 'Seleccionar todo';
                })()),
              ),
              const SizedBox(width: 8),
              if (_apiOptionsArticles.length > _maxArticleChipsCollapsed)
                TextButton(
                  onPressed: () =>
                      setState(() => _showAllArticles = !_showAllArticles),
                  child: Text(_showAllArticles ? 'Ocultar' : 'Mostrar más'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: (_showAllArticles
                    ? _apiOptionsArticles
                    : _apiOptionsArticles.take(_maxArticleChipsCollapsed))
                .map<Widget>((item) {
              final map = item as Map;
              final alb = map['id_albaran'];
              final id = map['id'];
              final key = '$alb-$id';
              final selected = _selectedArticleIds.contains(key);
              return FilterChip(
                label: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      (map['short_desc'] ?? map['name'] ?? map['label'] ?? '')
                          .toString(),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      (alb?.toString() ?? ''),
                      style: const TextStyle(
                          fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    if (selected) {
                      _selectedArticleIds.remove(key);
                      _articleQtyCtrls.remove(key)?.dispose();
                      _apiArticleFromAlbaran.removeWhere((el) {
                        final m = el as Map;
                        final art = (m['article'] as Map?) ?? {};
                        return key == '${m['id_albaran']}-${art['id']}';
                      });
                    } else {
                      final match = _apiArticleFromAlbaranAll.firstWhere(
                          (el) =>
                              '${(el as Map)['id_albaran']}-${((el as Map)['article'] as Map?)?['id']}' ==
                              key,
                          orElse: () => {});

                      if (match is Map && match.isNotEmpty) {
                        _selectedArticleIds.add(key);
                        final saved = match['saved'] ?? 0;
                        final q = saved is int
                            ? saved
                            : int.tryParse(saved.toString()) ?? 0;
                        match['quantity'] = q;
                        _apiArticleFromAlbaran.add(match);
                        warehousesBlackList.add(match['warehouse_current_id']);
                        _articleQtyCtrls[key] =
                            TextEditingController(text: q.toString());
                      }
                    }
                  });
                },
                selectedColor:
                    Theme.of(context).colorScheme.primary.withOpacity(0.2),
                checkmarkColor: Theme.of(context).colorScheme.primary,
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Builder(builder: (context) {
            final selected = _apiArticleFromAlbaran;
            if (selected.isEmpty) return const SizedBox.shrink();
            return Column(
              children: selected.map<Widget>((e) {
                final m = e as Map;
                final art = (m['article'] as Map?) ?? {};
                final name = (art['short_desc'] ?? '').toString();
                final saved = m['saved'] ?? 0;
                final k = '${m['id_albaran']}-${art['id']}';
                final initQty =
                    (m['quantity'] is num && (m['quantity'] as num) > 0)
                        ? m['quantity']
                        : saved;
                if (m['quantity'] == null ||
                    (m['quantity'] is num && (m['quantity'] as num) <= 0)) {
                  m['quantity'] = initQty;
                }
                final ctrl = _articleQtyCtrls[k] ??
                    TextEditingController(text: initQty.toString());
                _articleQtyCtrls[k] = ctrl;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, overflow: TextOverflow.ellipsis),
                            Text(
                              (m['id_albaran']?.toString() ?? ''),
                              style: const TextStyle(
                                  fontSize: 12, fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 100,
                            child: TextFieldComponent(
                              label: 'Cantidad',
                              controller: ctrl,
                              keyboardType: TextInputType.number,
                              formattings: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              onChanged: (val) {
                                int q = int.tryParse(val) ?? 0;
                                final maxV = saved is int
                                    ? saved
                                    : int.tryParse(saved.toString()) ?? 0;
                                if (q > maxV) {
                                  q = maxV;
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    ctrl.text = q.toString();
                                    ctrl.selection = TextSelection.fromPosition(
                                      TextPosition(offset: ctrl.text.length),
                                    );
                                  });
                                }
                                setState(() {
                                  m['quantity'] = q;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              final q = saved is int
                                  ? saved
                                  : int.tryParse(saved.toString()) ?? 0;
                              ctrl.text = q.toString();
                              ctrl.selection = TextSelection.fromPosition(
                                TextPosition(offset: ctrl.text.length),
                              );
                              setState(() {
                                m['quantity'] = q;
                              });
                            },
                            child: const Text('Max'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          }),
          const SizedBox(height: 12),
        ],
        // Selector cargado desde API
        _loadingOptions
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: LinearProgressIndicator(),
              )
            : SelectComponent(
                label: 'Seleccionar el almacén de destino',
                items: _buildItems(_apiOptions),
                value: _selectedOption,
                onChanged: (v) => setState(() => _selectedOption = v),
                validator: (v) => v == null ? 'Requerido' : null,
              ),
        const SizedBox(height: 12),
        // Matrícula del vehículo (requerido)
        Row(children: [
          Expanded(
            child: TextFieldComponent(
              label: 'Matrícula del vehículo',
              controller: _plateController,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          // Fecha y hora
          Expanded(
            child: TextFieldComponent(
              label: 'Fecha y hora de salida',
              controller: _dateTimeController,
              readOnly: true,
              onTap: _pickDateTime,
              suffixIcon: const Icon(Icons.calendar_today),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        // Estado (readonly/deshabilitado)
        SelectComponent(
          label: 'Estado',
          items: const [
            DropdownMenuItem(value: 'En proceso', child: Text('En proceso')),
          ],
          value: 'En proceso',
          onChanged: null,
        ),
        const SizedBox(height: 12),
        Card(
          color: Theme.of(context).colorScheme.primary,
          child: Padding(
            padding: EdgeInsets.all(12.0),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber,
                        color: Theme.of(context).colorScheme.onSecondary),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Atención',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSecondary),
                      ),
                    )
                  ],
                ),
                Text(
                  'la orden pasara a estado Recibido cuando el otro almacen confirme que ha sido recibido',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ],
      goBack: true,
      codeTitle: 'Crossdoking SGA',
      listWidgetBaseAppBar: [
        IconButton(
          onPressed: _canSubmit ? handleSubmit : null,
          icon: Icon(Icons.save,
              color: Theme.of(context).colorScheme.onSecondary),
          tooltip: 'Guardar',
        )
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
