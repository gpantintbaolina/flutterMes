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
  final int amountArticles;
  const SgaLocationCrossDockingForm({
    super.key,
    required this.amountArticles,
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
  List<dynamic> _apiArticleFromAlbaran = [];
  dynamic _selectedOptionArticles;

  // Selecciones de artículos (ids)
  Set<dynamic> _selectedArticleIds = <dynamic>{};
  bool _showAllArticles = false;
  static const int _maxArticleChipsCollapsed = 10;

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
      setState(() {
        _qtyController.text = widget.amountArticles.toString();
      });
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
      final data = res['data'] is List
          ? res['data'].map((el) => el['article']).toList()
          : [];
      final dataAlbaran = res['data'] is List ? res['data'] : [];
      setState(() {
        _apiArticleFromAlbaran = dataAlbaran;
        _apiOptionsArticles = data;
        _selectedArticleIds.clear();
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
    debugPrint('Buscar por albaran: ' + query);
    _fetchOptionsArticles(query);
    // Llama aquí a la función deseada usando "query"
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    return opts.map((o) {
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

  String? _qtyValidator(String? v) {
    if (v == null || v.trim().isEmpty) return 'Requerido';
    final n = int.tryParse(v.trim());
    if (n == null) return 'Número inválido';
    if (n < 1) return 'La cantidad mínima es 1';
    final max = widget.amountArticles;
    if (n > max) return 'La cantidad máxima es $max';
    return null;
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
        _qtyValidator(_qtyController.text) == null &&
        _plateValidator(_plateController.text) == null;
  }

  handleSubmit() async {
    // Lógica para enviar el formulario
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/locationsv2', // ajustar si aplica
        jsonData: FormData.fromMap({
          // 'id_article': widget.,
          'warehouse_id': _selectedOption,
          'quantity': int.parse(_qtyController.text.trim()),
          // 'article_location': _descController.text.trim(),
          // 'internal_location': _selectedInternalOption,
        }),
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
                  final allSelected =
                      _selectedArticleIds.length == _apiOptionsArticles.length;
                  setState(() {
                    if (allSelected) {
                      _selectedArticleIds.clear();
                    } else {
                      _selectedArticleIds = _apiOptionsArticles
                          .map((e) => (e as Map)['id'])
                          .where((id) => id != null)
                          .toSet();
                    }
                  });
                },
                child: Text(
                    _selectedArticleIds.length == _apiOptionsArticles.length
                        ? 'Deseleccionar todo'
                        : 'Seleccionar todo'),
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
              final id = map['id'];
              final label =
                  (map['short_desc'] ?? map['name'] ?? map['label'] ?? '')
                      .toString();
              final selected = _selectedArticleIds.contains(id);
              return FilterChip(
                label: Text(label, overflow: TextOverflow.ellipsis),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    if (selected) {
                      _selectedArticleIds.remove(id);
                    } else {
                      _selectedArticleIds.add(id);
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
        ],
        // Selector cargado desde API
        _loadingOptions
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: LinearProgressIndicator(),
              )
            : SelectComponent(
                label: 'Seleccionar opción',
                items: _buildItems(_apiOptions),
                value: _selectedOption,
                onChanged: (v) => setState(() => _selectedOption = v),
                validator: (v) => v == null ? 'Requerido' : null,
              ),
        const SizedBox(height: 12),
        // Campo numérico cantidad
        TextFieldComponent(
          label:
              'Cantidad de artículos: (${widget.amountArticles} disponibles)',
          controller: _qtyController,
          keyboardType: TextInputType.number,
          formattings: [FilteringTextInputFormatter.digitsOnly],
          validator: _qtyValidator,
          onChanged: (_) => setState(() {}),
        ),
        if (_qtyValidator(_qtyController.text) != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _qtyValidator(_qtyController.text)!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        const SizedBox(height: 12),
        // Matrícula del vehículo (requerido)
        Row(children: [
          Expanded(
            child: TextFieldComponent(
              label: 'Matrícula del vehículo',
              controller: _plateController,
              validator: _plateValidator,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          // Fecha y hora
          Expanded(
            child: TextFieldComponent(
              label: 'Fecha y hora',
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
      codeTitle: 'Ubicaciones SGA',
      listWidgetBaseAppBar: [
        IconButton(
          onPressed: _canSubmit
              ? () {
                  if (_formKey.currentState?.validate() != true) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    snackBarFinalSuccessful('Formulario válido'),
                  );
                }
              : null,
          icon: Icon(Icons.save,
              color: Theme.of(context).colorScheme.onSecondary),
          tooltip: 'Guardar',
        )
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
