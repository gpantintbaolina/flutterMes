import 'package:dio/dio.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaPicking extends StatefulWidget {
  const SgaPicking({
    super.key,
  });

  @override
  State<SgaPicking> createState() => _SgaLocationFormState();
}

class _SgaLocationFormState extends State<SgaPicking> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Selector desde API
  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  dynamic _selectedOption;

  // Ubicaciones internas por almacen
  List<dynamic> _internalOptions = [];
  dynamic _selectedInternalOption;

  // Datos guardados por almacén
  // ignore: unused_field
  List<Map<String, dynamic>>? _savedByWarehouse;
  List<Map<String, dynamic>> _savedList = [];
  final Map<int, TextEditingController> _rowControllers = {};
  final Map<int, TextEditingController> _descRowControllers = {};
  String _articleSearchQuery = '';
  // Búsqueda de artículos
  final TextEditingController _articleSearchController =
      TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // setState(() {
      //   _qtyController.text = widget.amountArticles.toString();
      // });
      _fetchOptions();
    });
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

  handleSubmit(
      {required String quantity,
      required String description,
      required dynamic receptionId}) async {
    // Lógica para enviar el formulario
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/locationsv2', // ajustar si aplica
        jsonData: FormData.fromMap({
          // 'reception_id': widget.idForm,
          'reception id': receptionId,
          'warehouse_id': _selectedOption,
          'quantity': int.parse(quantity.trim()),
          'article_location': description.trim(),
          'internal_location': _selectedInternalOption,
        }),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Formulario enviado correctamente'),
        );
        // handleArticlesFetch(_selectedOption);
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  handleArticlesFetch(v, {String? query}) async {
    setState(() {
      _articleSearchQuery = query ?? '';
    });
    try {
      final endpoint =
          'api/v1/sga/warehouses/stocks/article/stock/$query/warehouse/$v';
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: endpoint,
        loader: true,
      );
      final List<dynamic> data = res['data'];
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(data);
        setState(() {
          _savedByWarehouse = list;
          _savedList = list;
          _rowControllers.clear();
          _descRowControllers.clear();
          for (int i = 0; i < _savedList.length; i++) {
            final s = int.tryParse('${_savedList[i]['stock_quantity']}') ?? 0;
            _rowControllers[i] = TextEditingController(text: s.toString());
            _descRowControllers[i] = TextEditingController();
          }
        });
      }
    } on DioException catch (e) {
      if (mounted && e.response!.statusCode == 404) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(DioException(
              requestOptions: RequestOptions(path: ''),
              message: 'No se encontraron artículos'))),
        );
      }
    }
  }

  void _onArticleSearchChanged(String v) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (_selectedOption != null) {
        handleArticlesFetch(_selectedOption, query: v.trim());
      }
    });
  }

  @override
  void dispose() {
    _articleSearchController.dispose();
    for (final c in _rowControllers.values) {
      c.dispose();
    }
    for (final c in _descRowControllers.values) {
      c.dispose();
    }
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        // Selector cargado desde API
        _loadingOptions
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: LinearProgressIndicator(),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectComponent(
                    label: 'Seleccionar un almacén',
                    items: _buildItems(_apiOptions),
                    value: _selectedOption,
                    onChanged: (v) async {
                      setState(() {
                        _selectedOption = v;
                      });
                      if (v != null && _articleSearchQuery.isNotEmpty) {
                        handleArticlesFetch(v, query: _articleSearchQuery);
                      }
                    },
                    validator: (v) => v == null ? 'Requerido' : null,
                  ),
                  const SizedBox(height: 12),
                  if (_selectedOption != null) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _articleSearchController,
                      decoration: const InputDecoration(
                        labelText: 'Buscar artículo',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: _onArticleSearchChanged,
                    ),
                  ],
                ],
              ),
        const SizedBox(height: 12),
        if (_savedList.isNotEmpty) ...[
          const Text('Artículos guardados en almacén'),
          const SizedBox(height: 8),
          Column(
            children: List.generate(_savedList.length, (i) {
              final item = _savedList[i];
              final article = item['article'];
              final name = (article is Map)
                  ? (article['short_desc']?.toString() ?? '')
                  : '';
              final saved = int.tryParse('${item['stock_quantity']}') ?? 0;
              final ctrl = _rowControllers[i] ??
                  TextEditingController(text: saved.toString());
              _rowControllers[i] = ctrl;
              final descCtrl = TextEditingController();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              SizedBox(height: 12),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.start,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Ubicación interna: '),
                                  Text('${item['location_inner']?['name']}'),
                                ],
                              ),
                              SizedBox(height: 12),
                              Text('Disponible: $saved'),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 100,
                          child: TextField(
                            controller: ctrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            decoration: const InputDecoration(
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              final n = int.tryParse(v);
                              if (n != null && n > saved) {
                                ctrl.text = saved.toString();
                                ctrl.selection = TextSelection.fromPosition(
                                  TextPosition(offset: ctrl.text.length),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            // handleSubmit(
                            //     quantity: ctrl.text,
                            //     description: descCtrl.text,
                            //     receptionId: item['id']);
                          },
                          child: const Text('Recoger'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
        ],
      ],
      goBack: true,
      codeTitle: 'Picking SGA',
      listWidgetBaseAppBar: [],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
