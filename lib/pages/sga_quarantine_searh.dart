import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaQuarantineSearh extends StatefulWidget {
  const SgaQuarantineSearh({
    super.key,
  });

  @override
  State<SgaQuarantineSearh> createState() => _SgaQuarantineSearhState();
}

class _SgaQuarantineSearhState extends State<SgaQuarantineSearh> {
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
  String _movementType = 'traslado';
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  final Map<int, TextEditingController> _rowControllers = {};
  final Map<int, TextEditingController> _descRowControllers = {};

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

  handleSubmit() async {
    // Lógica para enviar el formulario

    // final FormData form = FormData.fromMap({
    //   'id_warehouse_to': _selectedOption,
    //   'vehicle_plate': _plateController.text.trim(),
    //   'datetime': _dateTimeController.text.trim(),
    //   'articles': _apiArticleFromAlbaran
    //       .map((e) => {
    //             'id': ((e as Map)['article'] as Map?)?['id'],
    //             'saved': (e as Map)['saved'],
    //             'quantity': (e as Map)['quantity'] ?? 0,
    //             'reception_id': (e as Map)['id'],
    //           })
    //       .toList(),
    //   'state': 'En proceso',
    //   'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
    // });
    // try {
    //   await GetHttpClientCustom().postDio(
    //     context: context,
    //     urlPath: 'api/v1/sga/articles/transfers/create', // ajustar si aplica
    //     jsonData: form,
    //   );
    //   if (mounted) {
    //     ScaffoldMessenger.of(context).showSnackBar(
    //       snackBarFinalSuccessful('Formulario enviado correctamente'),
    //     );
    //     Navigator.of(context).pop(); // Volver a la pantalla anterior
    //   }
    // } on DioException catch (e) {
    //   if (mounted) {
    //     ScaffoldMessenger.of(context).showSnackBar(
    //       snackBarFinalError(errorMessage(e)),
    //     );
    //   }
    // }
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

  handleArticlesFetch(v) async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/receptionsv2/savedByWarehouse/${v.toString()}',
        loader: true,
      );
      final List<dynamic> data = [
            {
              'id': 1,
              'article': {'short_desc': 'Artículo A'},
              'saved': 10,
            },
            {
              'id': 2,
              'article': {'short_desc': 'Artículo B'},
              'saved': 5,
            }
          ] ??
          res['data'];
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(data);
        setState(() {
          _savedByWarehouse = list;
          _savedList = list;
          _rowControllers.clear();
          _descRowControllers.clear();
          for (int i = 0; i < _savedList.length; i++) {
            final s = int.tryParse('${_savedList[i]['saved']}') ?? 0;
            _rowControllers[i] = TextEditingController(text: s.toString());
            _descRowControllers[i] = TextEditingController();
          }
        });
      }
    } catch (_) {}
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
                        _selectedInternalOption = null;
                        final sel = _apiOptions.firstWhere(
                          (o) {
                            if (o is Map) {
                              final val =
                                  o['id'] ?? o['value'] ?? o['code'] ?? o;
                              return val == v;
                            }
                            return o == v;
                          },
                          orElse: () => null,
                        );
                        _internalOptions = (sel is Map &&
                                sel['locations_into_warehouse'] is List)
                            ? List<dynamic>.from(
                                sel['locations_into_warehouse'])
                            : [];
                        handleArticlesFetch(v);
                      });
                    },
                    validator: (v) => v == null ? 'Requerido' : null,
                  ),
                  const SizedBox(height: 12),
                  // SelectComponent(
                  //   label: 'Ubicación interna',
                  //   items: _buildItems(_internalOptions),
                  //   value: _selectedInternalOption,
                  //   onChanged: (v) =>
                  //       setState(() => _selectedInternalOption = v),
                  //   validator: (v) => v == null ? 'Requerido' : null,
                  // ),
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
              final saved = int.tryParse('${item['saved']}') ?? 0;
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
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                            onPressed: () {}, child: const Text('Destruir')),
                        TextButton(
                            onPressed: () {}, child: const Text('Devolver')),
                        TextButton(
                          onPressed: null,
                          child: const Text('Aceptar'),
                        )
                      ],
                    )
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
        ],
      ],
      goBack: true,
      codeTitle: 'Cuarentena SGA',
      listWidgetBaseAppBar: [],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}

