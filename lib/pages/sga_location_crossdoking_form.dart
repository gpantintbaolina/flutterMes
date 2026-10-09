import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';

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

  int _currentStep = 0;

  bool _loadingOptions = false;
  List<dynamic> _warehouses = [];
  // Origen: solo los almacenes asignados al usuario. Destino: todos (_warehouses).
  List<dynamic> _myWarehouses = [];
  dynamic _selectedSourceWarehouse;
  dynamic _selectedDestinationWarehouse;

  List<dynamic> _stocks = [];
  bool _loadingStocks = false;
  Map<int, int> _selectedQuantities = {}; // stock id -> quantity
  String _searchQuery = '';
  final Map<int, TextEditingController> _step2QtyControllers = {};

  // Campos de formulario
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _dateTimeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouses();
    });
  }

  @override
  void dispose() {
    for (final c in _step2QtyControllers.values) {
      c.dispose();
    }
    _plateController.dispose();
    _dateTimeController.dispose();
    super.dispose();
  }

  Future<void> _fetchWarehouses() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list',
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      final mine = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
      );
      final mineData = (mine is Map && mine['data'] is List)
          ? mine['data']
          : (mine is List ? mine : []);
      setState(() {
        _warehouses = data;
        _myWarehouses = mineData;
      });
      final id = sgaDefaultWarehouseId(_myWarehouses, _selectedSourceWarehouse);
      if (id != null && id != _selectedSourceWarehouse) {
        _onSourceSelected(id, advance: false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar los almacenes'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  void _onSourceSelected(dynamic v, {bool advance = true}) {
    setState(() {
      _selectedSourceWarehouse = v;
      _stocks = [];
      _selectedQuantities = {};
      _step2QtyControllers.clear();
      _fetchStocks(v);
      if (advance) _currentStep = 1;
    });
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

  List<dynamic> get _filteredWarehouses {
    final excludedIds = _selectedSourceWarehouse == null
        ? <dynamic>{}
        : {_selectedSourceWarehouse};
    return _warehouses.where((o) {
      if (o is Map) {
        final val = o['id'] ?? o['value'] ?? o['code'];
        return !excludedIds.contains(val);
      }
      return !excludedIds.contains(o);
    }).toList();
  }

  bool get _canSubmit {
    return _selectedDestinationWarehouse != null &&
        _selectedQuantities.isNotEmpty &&
        _currentStep == 2;
  }

  Future<void> _fetchStocks(int warehouseId) async {
    setState(() => _loadingStocks = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/location/stocks/reception/$warehouseId',
      );
      final data = (res is Map && res['success'] == true && res['data'] is List)
          ? res['data']
          : [];
      setState(() {
        _stocks = data;
        _selectedQuantities = {}; // reset selections
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar los stocks'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingStocks = false);
    }
  }

  handleSubmit() async {
    final FormData form = FormData.fromMap({
      'id_warehouse_from': _selectedSourceWarehouse,
      'id_warehouse_to': _selectedDestinationWarehouse,
      'vehicle_plate': _plateController.text.trim(),
      'datetime': _dateTimeController.text.trim(),
      'articles': _selectedQuantities.entries.map((entry) {
        return {
          'stock_id': entry.key,
          'quantity': entry.value,

          //           'id': article is Map ? article['id'] : null,
          // 'saved': item.currentTotal,
          // 'reception_id': reception is Map ? reception['id'] : null,
          //           'id': article is Map ? article['id'] : null,
          // 'reception_id': reception is Map ? reception['id'] : null,
        };
      }).toList(),
      'status_id': 1,
      'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
    });
    final a = _selectedQuantities;
    print(a);
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/articles/transfers/create/crossdocking',
        jsonData: form,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Formulario enviado correctamente'),
        );
        Navigator.of(context).pop();
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  Step _buildStep1() {
    return Step(
      title: const Text('Seleccionar almacén de origen'),
      isActive: _currentStep == 0,
      content: _loadingOptions
          ? const LinearProgressIndicator()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectComponent(
                  label:
                      'Seleccionar el almacén desde el cual recoger artículos',
                  items: _buildItems(_myWarehouses),
                  value: _selectedSourceWarehouse,
                  onChanged: _myWarehouses.isEmpty ? null : _onSourceSelected,
                ),
                if (_myWarehouses.isEmpty) const SgaNoWarehouseNotice(),
              ],
            ),
    );
  }

  Step _buildStep2() {
    return Step(
      title: const Text('Seleccionar artículos a recoger'),
      isActive: _currentStep == 1,
      content: Column(
        children: [
          if (!_loadingStocks && _stocks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Buscar artículo',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ),
          if (_loadingStocks)
            const LinearProgressIndicator()
          else if (_stocks.isEmpty)
            const Text('No hay stocks disponibles')
          else
            ..._stocks.where((stock) {
              if (_searchQuery.isEmpty) return true;
              final article = stock['article'] as Map?;
              final shortDesc =
                  (article?['short_desc']?.toString() ?? '').toLowerCase();
              return shortDesc.contains(_searchQuery.toLowerCase());
            }).map((stock) {
              final stockId = stock['id'] as int;
              final article = stock['article'] as Map?;
              final warehouse = stock['warehouse'] as Map?;
              final stockQty = stock['stock_quantity'] as int?;
              final shortDesc = article?['short_desc']?.toString() ?? '';
              final whName = warehouse?['name']?.toString() ?? '';
              return Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(shortDesc,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('Stock disponible: $stockQty'),
                    Text('Almacén: $whName'),
                    const SizedBox(height: 8),
                    Builder(builder: (_) {
                      final qtyCtrl = _step2QtyControllers[stockId] ??
                          TextEditingController(
                              text: _selectedQuantities[stockId]?.toString() ??
                                  '');
                      _step2QtyControllers[stockId] = qtyCtrl;
                      return TextFormField(
                        controller: qtyCtrl,
                        decoration: InputDecoration(
                          labelText: 'Cantidad a recoger',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() {
                              _selectedQuantities.remove(stockId);
                              qtyCtrl.clear();
                            }),
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (v) {
                          final qty = int.tryParse(v);
                          if (qty == null || qty <= 0) {
                            _selectedQuantities.remove(stockId);
                          } else if (qty > (stockQty ?? 0)) {
                            final max = stockQty ?? 0;
                            qtyCtrl.text = max.toString();
                            qtyCtrl.selection = TextSelection.fromPosition(
                              TextPosition(offset: qtyCtrl.text.length),
                            );
                            _selectedQuantities[stockId] = max;
                          } else {
                            _selectedQuantities[stockId] = qty;
                          }
                          setState(() {});
                        },
                      );
                    }),
                  ],
                ),
              );
            }),
          if (_selectedQuantities.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                  '${_selectedQuantities.length} artículo(s) seleccionado(s)',
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.primary)),
            ),
        ],
      ),
    );
  }

  Step _buildStep3() {
    return Step(
      title: const Text('Configurar destino y detalles'),
      isActive: _currentStep == 2,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Selector del almacén de destino
          if (_loadingOptions)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: LinearProgressIndicator(),
            )
          else
            SelectComponent(
              label: 'Seleccionar el almacén de destino',
              items: _buildItems(_filteredWarehouses),
              value: _selectedDestinationWarehouse,
              onChanged: (v) =>
                  setState(() => _selectedDestinationWarehouse = v),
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
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber,
                          color: Theme.of(context).colorScheme.onSecondary),
                      const SizedBox(width: 8),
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
                  const Text(
                    'La orden pasará a estado Recibido cuando el otro almacén confirme que ha sido recibido',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        Stepper(
          physics: const NeverScrollableScrollPhysics(),
          currentStep: _currentStep,
          onStepContinue: () {
            if (_currentStep < 2) {
              setState(() => _currentStep += 1);
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) {
              setState(() => _currentStep -= 1);
            }
          },
          steps: [
            _buildStep1(),
            _buildStep2(),
            _buildStep3(),
          ],
          controlsBuilder: (context, details) {
            return Row(
              children: [
                if (details.stepIndex < 2)
                  ElevatedButton(
                    onPressed: ((details.stepIndex == 0 &&
                                _selectedSourceWarehouse != null) ||
                            (details.stepIndex > 0 &&
                                _selectedQuantities.isNotEmpty))
                        ? details.onStepContinue
                        : null,
                    child: const Text('Siguiente'),
                  ),
                if (details.stepIndex > 0)
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: const Text('Anterior'),
                  ),
              ],
            );
          },
        ),
      ],
      goBack: true,
      codeTitle: 'Crossdocking SGA',
      listWidgetBaseAppBar: [
        if (_currentStep == 2)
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
