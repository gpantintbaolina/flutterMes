import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sap_lipasam.dart';
import 'package:flutter_application_1/hooks/format_date.dart';

class SgaOrderLipasamSap extends StatefulWidget {
  const SgaOrderLipasamSap({super.key});

  @override
  State<SgaOrderLipasamSap> createState() => _SgaOrderLipasamSapState();
}

class _SgaOrderLipasamSapState extends State<SgaOrderLipasamSap> {
  List<dynamic> _apiOptions = [];
  dynamic _selectedWarehouse;
  // Selector de almacén (igual que SgaLocationForm)
  // ignore: unused_field
  bool _loadingOptions = false;

  void _showRecibirDialog(Map<String, dynamic> item) {
    final TextEditingController qtyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cantidad recibida'),
        content: TextField(
          controller: qtyCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Cantidad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final qty = qtyCtrl.text.trim();
              setState(() {
                _itemsSeleccionados.add({
                  'codeSku': item['MATNR'],
                  'quantity': qty,
                  'short_desc': item['TXZ01'],
                  'unit_measure': item['MEINS'],
                  'n_position_order': item['BNFPO'],
                  'cantidad_pendiente': item['MENGE_PDTE'],
                });
              });
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                snackBarFinalSuccessful('Item agregado'),
              );
            },
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
  }

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _desdeController = TextEditingController();
  final TextEditingController _hastaController = TextEditingController();
  final TextEditingController _orderNumberController = TextEditingController();
  final TextEditingController _providerNumberController =
      TextEditingController();
  final TextEditingController _fechaDocumentoController =
      TextEditingController();
  final TextEditingController _referenciaProveedorController =
      TextEditingController();
  final TextEditingController _fechaContabilizacionController =
      TextEditingController();

  int _currentStep = 0;
  String? _sapToken;
  List<Map<String, dynamic>> _pedidosMap = [];
  bool _loadingSap = false;
  bool _loadingSubmit = false;
  List<Map<String, dynamic>> _itemsSeleccionados = [];

  bool _exceedsPending(Map<String, dynamic> sel) {
    final qty = num.tryParse((sel['quantity'] ?? '0').toString()) ?? 0;
    final pending = num.tryParse(
            (sel['cantidad_pendiente'] ?? sel['cantidad_pendiente'] ?? '0')
                .toString()) ??
        0;
    return qty > pending;
  }

  bool _hasUnreportedExcesses() {
    return _itemsSeleccionados
        .any((sel) => _exceedsPending(sel) && sel['reported_excess'] != true);
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      controller.text =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      setState(() {});
    }
  }

  Future<void> _fetchWarehouseOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list',
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      setState(() => _apiOptions = data);
    } catch (_) {
      print('Error fetching warehouse options');
      // Silenciar, se mostrará select vacío
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  Future<void> handleSubmitSap() async {
    setState(() => _loadingSubmit = true);
    try {
      final fechaDocumento = formatDateYmd(
          DateTime.tryParse(_fechaDocumentoController.text) ?? DateTime.now());
      final fechaContabilizacion = formatDateYmd(
          DateTime.tryParse(_fechaContabilizacionController.text) ??
              DateTime.now());

      final pos = _itemsSeleccionados.map((e) {
        // parsear cantidad de forma robusta (acepta "9", "9.0", 9.0, etc.)
        final num? parsed = num.tryParse(e['quantity'].toString());
        final int cantidadInt = parsed == null
            ? 0
            : (parsed is double ? parsed.round() : parsed.toInt());
        return {
          "posicion": e['n_position_order'],
          "cantidad": cantidadInt,
          'unidadMedida': e['unit_measure'],
          'codigoArticulo': e['codeSku'],
          'short_desc': e['short_desc'],
        };
      }).toList();

      final filterPosCantidad = pos.map((e) {
        return {
          "posicion": e['posicion'],
          "cantidad": e['cantidad'],
        };
      }).toList();
      final loginRes = await SapLipasamService().login();
      _sapToken = loginRes['token'];
      final consultar = await SapLipasamService().generarAlbaran(
        token: _sapToken!,
        fechaDeDocumento: fechaDocumento,
        fechaDeContabilizacion: fechaContabilizacion,
        numeroPedido: _orderNumberController.text,
        posiciones: filterPosCantidad,
        referenciaProveedor: _referenciaProveedorController.text,
      );
      final codeAlbaran = consultar['albaran'];
      if (codeAlbaran == null) {
        if (consultar['log'] is Map && mounted) {
          final errorNoKnown = {"MESSAGE": "Error desconocido desde SAP"};
          final List logList = consultar['log']['item'] is List
              ? consultar['log']['item'] as List
              : [];
          final first = logList.isNotEmpty ? logList[0] : errorNoKnown;
          final message = first['MESSAGE'] ?? 'Error desconocido desde SAP';
          snackBarFinalErrorFull(context: context, e: message.toString());
        }
        return;
      }
      final products = pos.map((e) {
        return {
          "code_sku": e['codigoArticulo'],
          "quantityValidated": e['cantidad'],
          "unit_measure": e['unidadMedida'],
          "short_desc": e['short_desc'],
        };
      }).toList();
      await handleSubmitForProduct(products,
          {'id_albaran': codeAlbaran, 'n_pedido': _orderNumberController.text});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Item guardado'),
        );
        Navigator.of(context).pop();
      }
      setState(() => _loadingSubmit = false);
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingSubmit = false);
    }
  }

  Future<void> handleSubmitForProduct(
      List<Map<String, dynamic>> products, Map<String, dynamic> albaran) async {
    try {
      final formData = FormData.fromMap({
        'date': DateTime.now().toIso8601String(),
        'check_albaran': 1,
        'check_price': 0,
        'images_report': jsonEncode([]),
        'products': jsonEncode(products),
        // id_albaran DEBERA VENIR DEL SAP
        'warehouse_current_id': _selectedWarehouse,
        'n_pedido': _orderNumberController.text,
        'n_proveedor': _providerNumberController.text,
        'id_albaran': albaran['id_albaran'],
      });
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/receptionsv2',
        jsonData: formData,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Item guardado'),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  isAnArticle(e) async {
    try {
      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/articles/validate',
        jsonData: FormData.fromMap(
            {'sku_code': e['codeSku'], 'short_desc': e['short_desc']}),
      );
      final Map data = jsonDecode(res.data)['data'];
      return data;
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
      rethrow;
    }
  }

  saveArticleInWarehouse(e, warehouseId) async {
    try {
      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/stocks/create',
        jsonData: FormData.fromMap({
          'article_id': e['id'],
          'warehouse_id': _selectedWarehouse,
          'location_inner_id': warehouseId,
          'internal_location': warehouseId,
          'stock_quantity': e['quantity'],
          'entry_date': DateTime.now().toIso8601String(),
        }),
      );
      final data = jsonDecode(res.data)['data'];
      return data;
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
      rethrow;
    }
  }

  reportToIncident(e, textReport) async {
    try {
      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/incidents/create',
        jsonData: FormData.fromMap({
          'article_in_warehouse_id': e['id'],
          'description': textReport,
          'status_id': 1,
          'type_id': 1,
          'printed_qr': 0,
          'reception_id': null,
          'isIncident': 1,
          'currentTotal': e['stock_quantity'],
        }),
      );
      final data = jsonDecode(res.data)['data'];
      return data;
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
      rethrow;
    }
  }

  handleSubmit(sel, dialogSelectedWarehouse, text) async {
    try {
      final serchArticle = await isAnArticle(sel);
      final savedArticle = await saveArticleInWarehouse(
          {'id': serchArticle['id'], ...sel}, dialogSelectedWarehouse);
      final reportedIncident = await reportToIncident(savedArticle, text);
      if (mounted && reportedIncident != null) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incidencia reportada y item removido')),
        );
        setState(() {
          sel['reported_excess'] = true;
          _itemsSeleccionados.remove(sel);
        });
      }
    } catch (e) {
      // print('Error en el manejo del envío: $e');
    }
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    final seen = <dynamic>{};
    return opts
        .map((o) {
          dynamic val;
          String label;
          if (o is Map) {
            val = o['id'] ?? o['value'] ?? o['code'] ?? o;
            label =
                (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
                    .toString();
          } else {
            val = o;
            label = o.toString();
          }
          if (seen.contains(val)) return null;
          seen.add(val);
          return DropdownMenuItem(value: val, child: Text(label));
        })
        .whereType<DropdownMenuItem>()
        .toList();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouseOptions();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      codeTitle: 'Lipasam SAP',
      keyForm: _formKey,
      goBack: true,
      widgetList: [
        if (_loadingSap || _loadingSubmit) const LinearProgressIndicator(),
        Stepper(
          currentStep: _currentStep,
          physics: NeverScrollableScrollPhysics(),
          controlsBuilder: (context, details) {
            final blocking = _currentStep == 2 &&
                _itemsSeleccionados.any((sel) {
                  final qty =
                      num.tryParse((sel['quantity'] ?? '0').toString()) ?? 0;
                  final pending = num.tryParse((sel['cantidad_pendiente'] ??
                              sel['cantidad_pendiente'] ??
                              '0')
                          .toString()) ??
                      0;
                  return qty > pending && sel['reported_excess'] != true;
                });
            final noItems = _currentStep == 2 && _itemsSeleccionados.isEmpty;
            final disabled =
                _loadingSap || _loadingSubmit || blocking || noItems;
            return Row(
              children: [
                ElevatedButton(
                  onPressed: disabled ? null : details.onStepContinue,
                  child: _currentStep == 2 && _loadingSubmit
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('Continuar'),
                ),
                if (_currentStep > 0) const SizedBox(width: 8),
                if (_currentStep > 0)
                  OutlinedButton(
                      onPressed: (_loadingSap || _loadingSubmit)
                          ? null
                          : details.onStepCancel,
                      child: const Text('Atrás')),
              ],
            );
          },
          onStepContinue: () async {
            if (_currentStep == 0) {
              if (_formKey.currentState!.validate()) {
                setState(() => _loadingSap = true);
                try {
                  final loginRes = await SapLipasamService().login();
                  _sapToken = loginRes['token'];
                  final consultar = await SapLipasamService().consultarPedidos(
                    token: _sapToken!,
                    desde: _desdeController.text,
                    hasta: _hastaController.text,
                    numeroPedido: _orderNumberController.text,
                    numeroProveedor: _providerNumberController.text,
                  );
                  final raw = consultar['posiciones']?['item'];
                  List<Map<String, dynamic>> pedidosMap = [];
                  if (raw is List) {
                    pedidosMap = raw
                        .map((e) => Map<String, dynamic>.from(e as Map))
                        .toList();
                  } else if (raw is Map) {
                    pedidosMap = [Map<String, dynamic>.from(raw)];
                  }
                  setState(() {
                    _itemsSeleccionados = [];
                    _pedidosMap = pedidosMap;
                    _currentStep = 1;
                    _loadingSap = false;
                  });
                } catch (e) {
                  if (mounted) setState(() => _loadingSap = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error SAP: $e')),
                  );
                  return;
                }
              }
            } else if (_currentStep == 1) {
              setState(() => _currentStep = 2);
            } else if (_currentStep == 2) {
              if (_hasUnreportedExcesses()) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Hay items con exceso sin reportar')),
                );
                return;
              }
              if (_fechaDocumentoController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Fecha de documento es requerida')),
                );
                return;
              }
              await handleSubmitSap();
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) {
              setState(() {
                _currentStep -= 1;
              });
            }
          },
          steps: [
            Step(
              title: const Text('Datos'),
              isActive: _currentStep == 0,
              state: _currentStep == 0 ? StepState.editing : StepState.complete,
              content: Column(
                children: [
                  SelectComponent(
                    label: 'Almacén',
                    items: _buildItems(_apiOptions),
                    value: _selectedWarehouse,
                    onChanged: (v) => setState(() => _selectedWarehouse = v),
                    validator: (v) => v == null ? 'Requerido' : null,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _desdeController,
                          readOnly: true,
                          decoration: const InputDecoration(labelText: 'Desde'),
                          onTap: () => _pickDate(_desdeController),
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Campo requerido'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16.0),
                      Expanded(
                        child: TextFormField(
                          controller: _hastaController,
                          readOnly: true,
                          decoration: const InputDecoration(labelText: 'Hasta'),
                          onTap: () => _pickDate(_hastaController),
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Campo requerido'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16.0),
                  DefaultTabController(
                    length: 1,
                    initialIndex: 0,
                    child: Column(
                      children: [
                        const TabBar(
                          dividerColor: Colors.transparent,
                          tabs: [
                            Tab(text: 'Número de pedido'),
                            // Tab(text: 'Número de proveedor'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 80,
                          child: TabBarView(
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              TextFormField(
                                controller: _orderNumberController,
                                decoration: const InputDecoration(
                                    labelText: 'Número de pedido'),
                                validator: (v) {
                                  final order =
                                      _orderNumberController.text.trim();
                                  final prov =
                                      _providerNumberController.text.trim();
                                  if (order.isEmpty && prov.isEmpty) {
                                    return 'Ingrese pedido o proveedor';
                                  }
                                  if (order.isNotEmpty && prov.isNotEmpty) {
                                    return 'Ingrese solo uno';
                                  }
                                  return null;
                                },
                              ),
                              // TextFormField(
                              //   controller: _providerNumberController,
                              //   decoration: const InputDecoration(
                              //       labelText: 'Número de proveedor'),
                              //   validator: (v) {
                              //     final order =
                              //         _orderNumberController.text.trim();
                              //     final prov =
                              //         _providerNumberController.text.trim();
                              //     if (order.isEmpty && prov.isEmpty) {
                              //       return 'Ingrese pedido o proveedor';
                              //     }
                              //     if (order.isNotEmpty && prov.isNotEmpty) {
                              //       return 'Ingrese solo uno';
                              //     }
                              //     return null;
                              //   },
                              // ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Step(
              title: const Text('Pedidos'),
              isActive: _currentStep >= 1,
              state: _currentStep >= 1 ? StepState.indexed : StepState.disabled,
              content: _pedidosMap.isEmpty
                  ? const Text('Sin resultados')
                  : Column(
                      children: _pedidosMap.map((item) {
                        final menge = item['MENGE'] ?? item['menge'] ?? '';
                        final preis = item['PREIS'] ?? item['preis'] ?? '';
                        final txz01 = item['TXZ01'] ?? item['txz01'] ?? '';
                        final waers = item['WAERS'] ?? item['waers'] ?? '';
                        final matnr = item['MATNR'] ?? item['matnr'] ?? '';
                        final peinh = item['PEINH'] ?? item['peinh'] ?? '';
                        final mengePdte =
                            item['MENGE_PDTE'] ?? item['menge_pdte'] ?? '';
                        final importe =
                            item['IMPORTE'] ?? item['importe'] ?? '';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8.0,
                                  children: [
                                    Text('Nombre del artículo',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$txz01',
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 16.0),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Cantidad de artículo',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$menge',
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Precio del artículo',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$preis',
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Cantidad base precio',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$peinh',
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Importe total',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$importe',
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Cantidad pendiente',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$mengePdte',
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Moneda',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$waers',
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Código del artículo',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8.0),
                                        child: Text(
                                          '$matnr',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: ElevatedButton(
                                    onPressed: () => _showRecibirDialog(item),
                                    child: const Text('Validar cantidad'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
            Step(
              title: const Text('Seleccionados'),
              isActive: _currentStep >= 2,
              state: _currentStep >= 2 ? StepState.indexed : StepState.disabled,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _fechaDocumentoController,
                    readOnly: true,
                    decoration:
                        const InputDecoration(labelText: 'Fecha de documento'),
                    onTap: () => _pickDate(_fechaDocumentoController),
                  ),
                  TextField(
                    controller: _fechaContabilizacionController,
                    readOnly: true,
                    decoration: const InputDecoration(
                        labelText: 'Fecha de contabilización'),
                    onTap: () => _pickDate(_fechaContabilizacionController),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _referenciaProveedorController,
                    decoration: const InputDecoration(
                        labelText: 'Referencia del proveedor'),
                  ),
                  const SizedBox(height: 12),
                  if (_itemsSeleccionados.isEmpty)
                    const Text('Sin items seleccionados')
                  else
                    ..._itemsSeleccionados.map((sel) {
                      final code = sel['codeSku'] ?? '';
                      final qty = sel['quantity'] ?? '';
                      final desc = sel['short_desc'] ?? '';
                      final pending = sel['cantidad_pendiente'] ?? '';
                      final qtyNum = num.tryParse(qty.toString()) ?? 0;
                      final pendingNum = num.tryParse(pending.toString()) ?? 0;
                      final exceeds = qtyNum > pendingNum;
                      final reported = sel['reported_excess'] == true;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$desc'),
                              Text('Código: $code'),
                              Text(
                                  'Cant recibida: $qty  |  Pendiente: $pending'),
                              const SizedBox(height: 8),
                              Column(
                                children: [
                                  OutlinedButton(
                                    onPressed: () {
                                      setState(() {
                                        _itemsSeleccionados.remove(sel);
                                      });
                                    },
                                    child: const Text('Remover'),
                                  ),
                                  // OutlinedButton(
                                  //   onPressed: () {
                                  //     handleSubmitForProduct([
                                  //       {
                                  //         "sku_code": sel['codeSku'],
                                  //         "quantityValidated": sel['quantity'],
                                  //         "unit_measure": sel['unit_measure'],
                                  //         "short_desc": sel['short_desc'],
                                  //       }
                                  //     ], {
                                  //       'id_albaran':
                                  //           'PRUEBA-${DateTime.now().millisecondsSinceEpoch}',
                                  //       'n_pedido': _orderNumberController.text
                                  //     });
                                  //   },
                                  //   child: const Text('Enviar a SGA (PRUEBA)'),
                                  // ),
                                  if (exceeds && !reported)
                                    OutlinedButton(
                                      onPressed: () {
                                        showDialog(
                                          context: context,
                                          builder: (context) {
                                            dynamic _dialogSelectedWarehouse =
                                                null;
                                            TextEditingController
                                                _obsController =
                                                TextEditingController();
                                            return AlertDialog(
                                              title: const Text(
                                                  'Reportar incidencia'),
                                              content: SingleChildScrollView(
                                                child: Column(
                                                  children: [
                                                    TextSingleComponent(
                                                        textContent:
                                                            'Indique a cual Ubicación interna debera guardarse esta solicitud.'),
                                                    SizedBox(height: 12),
                                                    SelectComponent(
                                                      label:
                                                          'Ubicación interna',
                                                      items: _buildItems(
                                                        _apiOptions
                                                            .where((a) {
                                                              return a['id'] ==
                                                                  _selectedWarehouse;
                                                            })
                                                            .map((o) => o[
                                                                'locations_into_warehouse'])
                                                            .where((x) =>
                                                                x != null)
                                                            .expand((x) =>
                                                                x is List
                                                                    ? x
                                                                    : [x])
                                                            .where((y) {
                                                              return y[
                                                                      'location_types_id'] ==
                                                                  2;
                                                            })
                                                            .toList(),
                                                      ),
                                                      value:
                                                          _dialogSelectedWarehouse,
                                                      onChanged: (v) {
                                                        _dialogSelectedWarehouse =
                                                            v;
                                                      },
                                                      validator: (v) =>
                                                          v == null
                                                              ? 'Requerido'
                                                              : null,
                                                    ),
                                                    SizedBox(height: 12),
                                                    TextFormField(
                                                      controller:
                                                          _obsController,
                                                      maxLines: 3,
                                                      decoration:
                                                          const InputDecoration(
                                                        labelText:
                                                            'Observaciones',
                                                        border:
                                                            OutlineInputBorder(),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.of(context)
                                                          .pop(),
                                                  child: const Text('Cancelar'),
                                                ),
                                                ElevatedButton(
                                                  onPressed: () async {
                                                    if (_dialogSelectedWarehouse ==
                                                        null) {
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(
                                                        const SnackBar(
                                                            content: Text(
                                                                'Seleccione un almacén')),
                                                      );
                                                      return;
                                                    }
                                                    handleSubmit(
                                                        sel,
                                                        _dialogSelectedWarehouse,
                                                        _obsController.text);
                                                  },
                                                  child:
                                                      const Text('Confirmar'),
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                      },
                                      child: const Text('Reportar incidencia'),
                                    ),
                                  if (exceeds && reported)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 8.0),
                                      child: Text('Exceso reportado',
                                          style:
                                              TextStyle(color: Colors.orange)),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
