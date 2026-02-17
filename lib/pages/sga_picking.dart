import 'package:dio/dio.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/qr_scanner_component.dart';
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

  // Datos guardados por almacén
  // ignore: unused_field
  List<Map<String, dynamic>>? _savedByWarehouse;
  List<Map<String, dynamic>> _savedList = [];
  final Map<int, TextEditingController> _rowControllers = {};
  final Map<int, TextEditingController> _descRowControllers = {};
  final Map<int, bool> _scannedByIndex = {};
  String _articleSearchQuery = '';
  // Búsqueda de artículos
  final TextEditingController _articleSearchController =
      TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  Timer? _debounce;
  int _currentStep = 0;
  String _movementType = 'consumo'; // 'traslado', 'traslado_interno', 'consumo'
  dynamic _step1Warehouse;
  dynamic _locationInner;
  final List<Map<String, dynamic>> _pickedItems = [];

  // Variables para consumo interno (FASE 1)
  bool _loadingPickingOrders = false;
  List<dynamic> _pickingOrders = [];
  dynamic _selectedPickingOrder;
  Map<String, dynamic>? _pickingOrderDetails;
  int? _movementTypeIdSalida;
  Map<String, dynamic>? _outputOrderInfo;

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

  // Helper para mostrar SnackBars de forma segura
  void _showSnackBarSafe(String message, {bool isError = true}) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        if (isError) {
          ScaffoldMessenger.of(context)
              .showSnackBar(snackBarFinalError(message));
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(snackBarFinalSuccessful(message));
        }
      } catch (e) {
        // Ignorar errores de SnackBar si el widget ya no está montado
      }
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
        _showSnackBarSafe('No se pudieron cargar las opciones');
      }
    } finally {
      if (mounted) {
        setState(() => _loadingOptions = false);
      }
    }
  }

  // FASE 3.1: Función para cargar órdenes de picking (SIMPLIFICADA)
  Future<void> _fetchPickingOrders(int warehouseId) async {
    if (!mounted) return;

    try {
      // Método simplificado: obtener todas las órdenes de picking de tipo output
      // y filtrar por estado. La verificación del tipo de orden de salida se hará
      // cuando el usuario seleccione una orden específica
      // Intentar primero sin paginate, si falla usar paginate=0
      dynamic res;
      try {
        res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/sga/picking/orders/list',
          loader:
              true, // Mostrar loader para que el usuario sepa que está cargando
        );
      } catch (e) {
        res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/sga/picking/orders/list?paginate=0',
          loader: true,
        );
      }

      if (!mounted) {
        return;
      }

      // Verificar si la respuesta es un error HTML
      if (res is String && res.contains('<!doctype html>')) {
        if (mounted) {
          setState(() => _loadingPickingOrders = false);
          _showSnackBarSafe(
              'Error del servidor al cargar órdenes de picking. Por favor, intente más tarde.');
        }
        return;
      }

      final List<dynamic> data =
          (res is Map && res['data'] is Map && res['data']['data'] is List)
              ? res['data']['data']
              : (res is Map && res['data'] is List)
                  ? res['data']
                  : (res is List ? res : []);

      // Filtrar órdenes: origin_type="output" y que tengan "Consumo interno" en observations
      // El estado se verificará cuando se seleccione la orden (consultando la orden de salida asociada)
      final filtered = data.where((order) {
        final originType = order['origin_type']?.toString().toLowerCase();
        final observations =
            order['observations']?.toString().toLowerCase() ?? '';
        final matches =
            originType == 'output' && observations.contains('consumo interno');
        return matches;
      }).toList();

      if (mounted) {
        setState(() {
          _pickingOrders = filtered.cast<Map<String, dynamic>>();
          _loadingPickingOrders = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingPickingOrders = false);
        _showSnackBarSafe(
            'No se pudieron cargar las órdenes de picking: ${e.toString()}');
      }
    }
  }

  // FASE 3.2: Obtener tipo de movimiento de salida
  Future<void> _fetchMovementTypeSalida() async {
    if (!mounted) return;

    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/movements/types/list?paginate=false',
        loader: false,
      );

      final List<dynamic> data =
          (res is Map && res['data'] is Map && res['data']['data'] is List)
              ? res['data']['data']
              : (res is Map && res['data'] is List)
                  ? res['data']
                  : (res is List ? res : []);

      // Buscar tipo de movimiento de salida (is_outcoming = 1)
      try {
        final salidaType = data.firstWhere(
          (type) => type['is_outcoming'] == 1 || type['is_outcoming'] == true,
        ) as Map<String, dynamic>?;

        if (salidaType != null && mounted) {
          setState(() {
            _movementTypeIdSalida = salidaType['id'];
          });
        }
      } catch (e) {
        // No se encontró tipo de movimiento de salida
      }
    } catch (e) {}
  }

  // FASE 4.1: Cargar detalles de orden de picking
  Future<void> _loadPickingOrderDetails(int orderId) async {
    if (!mounted) return;

    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/picking/orders/$orderId',
        loader: true,
      );

      final orderData = res is Map && res['data'] is Map ? res['data'] : res;

      // Obtener información de la orden de salida asociada
      final entities = orderData['entities'] as List?;
      if (entities != null && entities.isNotEmpty) {
        final outputEntity = entities.firstWhere(
          (e) => e['type'] == 'output',
          orElse: () => null,
        );

        if (outputEntity != null && outputEntity['id'] != null) {
          try {
            final outputRes = await GetHttpClientCustom().getDio(
              context: context,
              urlPath: 'api/v1/sga/output/orders/${outputEntity['id']}',
              loader: false,
            );

            final outputData = outputRes is Map && outputRes['data'] is Map
                ? outputRes['data']
                : outputRes;

            if (mounted) {
              setState(() {
                _outputOrderInfo = outputData is Map
                    ? Map<String, dynamic>.from(outputData)
                    : null;
              });
            }
          } catch (e) {
            // Si falla, continuar sin la info de la orden de salida
          }
        }
      }

      if (mounted) {
        setState(() {
          _pickingOrderDetails =
              orderData is Map ? Map<String, dynamic>.from(orderData) : null;
        });

        // Cargar artículos de la orden
        final details = orderData['details'] as List? ?? [];
        await _loadArticlesFromPickingOrder(details);
      }
    } catch (e) {
      if (mounted) {
        _showSnackBarSafe('No se pudieron cargar los detalles de la orden');
      }
    }
  }

  // FASE 4.2: Cargar artículos desde orden de picking
  Future<void> _loadArticlesFromPickingOrder(List<dynamic> details) async {
    if (_step1Warehouse == null || !mounted) {
      return;
    }

    if (details.isEmpty) {
      if (mounted) {
        setState(() {
          _savedList = [];
          _pickedItems.clear();
        });
      }
      return;
    }

    try {
      final List<Map<String, dynamic>> articlesList = [];

      for (int i = 0; i < details.length; i++) {
        final detail = details[i];
        if (!mounted) {
          break;
        }

        final articleId = detail['article_id'];
        final originId = detail['origin_id'];
        final requestedQty = detail['requested_quantity'] ?? 0;
        final pickedQty = detail['picked_quantity'] ?? 0;
        final remainingQty = requestedQty - pickedQty;

        // Omitir si ya está completo
        if (remainingQty <= 0) {
          continue;
        }

        // Buscar el artículo en el stock del almacén
        final article = detail['article'];
        try {
          if (article == null) {
            // Intentar agregar el artículo de todas formas con información mínima
            articlesList.add({
              'article_id': articleId,
              'requested_quantity': requestedQty,
              'picked_quantity': pickedQty,
              'remaining_quantity': remainingQty,
              'origin_id': originId,
              'picking_detail_id': detail['id'],
              'stock_quantity': 0,
              'stock_quantity_from_q': 0,
              'location_inner_id': originId,
              'warehouse_id': _step1Warehouse,
              'article': {
                'id': articleId,
                'code': '',
                'short_desc': 'Artículo $articleId'
              },
            });
            continue;
          }

          final articleCode =
              article['code'] ?? article['id']?.toString() ?? '';

          // Intentar consultar stock incluso si articleCode está vacío
          if (articleCode.isEmpty) {
            articlesList.add({
              'article_id': articleId,
              'article': article,
              'requested_quantity': requestedQty,
              'picked_quantity': pickedQty,
              'remaining_quantity': remainingQty,
              'origin_id': originId,
              'picking_detail_id': detail['id'],
              'stock_quantity': 0,
              'stock_quantity_from_q': 0,
              'location_inner_id': originId,
              'warehouse_id': _step1Warehouse,
            });
            continue;
          }

          final stockRes = await GetHttpClientCustom().getDio(
            context: context,
            urlPath:
                'api/v1/sga/warehouses/stocks/article/stock/$articleCode/warehouse/$_step1Warehouse',
            loader: false,
          );

          if (!mounted) {
            break;
          }

          final List<dynamic> stockData = stockRes['data'] ?? [];
          articlesList.addAll(stockData
              .where((s) => s['id_incident'] != null)
              .map<Map<String, dynamic>>((s) {
            return {
              'article_id': articleId,
              'article': article,
              'requested_quantity': requestedQty,
              'picked_quantity': pickedQty,
              'remaining_quantity': remainingQty,
              'origin_id': originId,
              'picking_detail_id': detail['id'],
              'stock_quantity': s['total_items'] ?? 0,
              'stock_quantity_from_q': s['total_items'] ?? 0,
              'location_inner_id': s['shelf']['location_inner']['id'],
              'location_name':
                  '${s['shelf']['location_inner']['name']} Repisa: ${s['shelf']['name']}',
              'id_incident': s['id_incident'],
              'warehouse_id': _step1Warehouse,
            };
          }).toList());
        } catch (e) {
          snackBarFinalErrorFull(
              context: context,
              e: 'Articulo ${article['short_desc'] ?? articleId}: no disponible en el stock del almacén');
          // Si falla la consulta de stock, agregar el artículo con stock 0 para que el usuario lo vea y pueda reportar el error
        }
      }

      if (mounted) {
        setState(() {
          _pickedItems.clear();
          _savedByWarehouse = articlesList;
          _savedList = articlesList;
          _scannedByIndex.clear();
          _rowControllers.clear();
          _descRowControllers.clear();

          for (int i = 0; i < _savedList.length; i++) {
            final remaining = _savedList[i]['remaining_quantity'] ?? 0;
            final available = _savedList[i]['stock_quantity'] ?? 0;
            final initialQty = remaining < available ? remaining : available;
            _rowControllers[i] =
                TextEditingController(text: initialQty.toString());
            _descRowControllers[i] = TextEditingController();
          }
        });
      } else {}
    } catch (e) {
      if (mounted) {
        _showSnackBarSafe(
            'Error al cargar artículos de la orden: ${e.toString()}');
      }
    }
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    try {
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
    } catch (e) {
      return [];
    }
  }

  List<DropdownMenuItem> _buildItemsInner(List opts) {
    final inners = opts
        .where((o) => o['id'] == _step1Warehouse)
        .map((o) {
          if (o is Map) {
            final locations = o['locations_into_warehouse'] ?? [];
            return locations;
          }
          return [];
        })
        .expand((e) => e)
        .toList();
    return inners.map((o) {
      if (o is Map) {
        final val = o['id'];
        final label = o['name'];
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
  }

  // FASE 7: Función de submit para consumo interno
  Future<void> _handleSubmitConsumo() async {
    // Validaciones
    if (_selectedPickingOrder == null) {
      _showSnackBarSafe('No hay orden de picking seleccionada');
      return;
    }
    if (_pickingOrderDetails == null) {
      _showSnackBarSafe('No hay detalles de orden de picking');
      return;
    }
    if (_movementTypeIdSalida == null) {
      _showSnackBarSafe('No se encontró el tipo de movimiento de salida');
      return;
    }
    if (_pickedItems.isEmpty) {
      _showSnackBarSafe('Debe recoger al menos un artículo');
      return;
    }
    if (_step1Warehouse == null) {
      _showSnackBarSafe('No hay almacén seleccionado');
      return;
    }

    try {
      final pickingCode = _pickingOrderDetails!['code'] ?? '';
      // Obtener el ID de la orden de salida desde entities o desde origin_id
      int? outputOrderId;
      final entities = _pickingOrderDetails!['entities'] as List?;
      if (entities != null && entities.isNotEmpty) {
        final outputEntity = entities.firstWhere(
          (e) => e['type'] == 'output',
          orElse: () => null,
        );
        outputOrderId = outputEntity?['id'];
      }
      // Si no se encuentra en entities, intentar desde origin_id (puede ser el ID directo)
      if (outputOrderId == null && _pickingOrderDetails!['origin_id'] != null) {
        outputOrderId = _pickingOrderDetails!['origin_id'] is int
            ? _pickingOrderDetails!['origin_id']
            : int.tryParse(_pickingOrderDetails!['origin_id'].toString());
      }

      // 7.2: Registrar movimientos de salida para cada artículo
      int successCount = 0;
      int errorCount = 0;

      for (final item in _pickedItems) {
        try {
          final movementData = FormData.fromMap({
            'article_id': item['article_id'],
            'type_id': _movementTypeIdSalida,
            'origin_id': item['origin_id'] ?? item['location_inner_id'],
            'warehouse_id': _step1Warehouse,
            'quantity': item['quantity'],
            'unit_measure': 'UND',
            'observations': 'Movimiento generado por picking $pickingCode',
          });

          await GetHttpClientCustom().postDio(
            context: context,
            urlPath: 'api/v1/sga/movements/create',
            jsonData: movementData,
            loader: false,
          );

          successCount++;
        } catch (e) {
          errorCount++;
          // Continuar con los demás movimientos
        }
      }

      if (errorCount > 0) {
        _showSnackBarSafe(
            'Se registraron $successCount movimientos, $errorCount fallaron');
      }

      // 7.3: Actualizar orden de picking
      final details = _pickingOrderDetails!['details'] ?? [];
      final updatedDetails = details.map<Map<String, dynamic>>((detail) {
        // Buscar si este detalle fue recogido
        final pickedItem = _pickedItems.firstWhere(
          (item) => item['picking_detail_id'] == detail['id'],
          orElse: () => {},
        );

        if (pickedItem.isNotEmpty) {
          final newPickedQty =
              (detail['picked_quantity'] ?? 0) + (pickedItem['quantity'] ?? 0);
          final requestedQty = detail['requested_quantity'] ?? 0;
          final lineStatus =
              newPickedQty >= requestedQty ? 'Completado' : 'Pendiente';

          return {
            ...detail,
            'picked_quantity': newPickedQty,
            'line_status': lineStatus,
          };
        }

        return Map<String, dynamic>.from(detail);
      }).toList();

      // Los detalles deben enviarse como JSON string
      final detailsJsonString = jsonEncode(updatedDetails);
      final pickingUpdateData = FormData.fromMap({
        'code': pickingCode,
        'origin_type': 'output',
        'type': 'Discreto',
        'observations': 'Picking ejecutado - Consumo interno',
        'details': detailsJsonString,
      });

      // Intentar actualizar la orden de picking
      try {
        await GetHttpClientCustom().putDio(
          context: context,
          urlPath: 'api/v1/sga/picking/orders/$_selectedPickingOrder',
          jsonData: pickingUpdateData,
          loader: false,
        );
      } catch (e) {
        // Continuar con la actualización de orden de salida
      }

      // 7.4: Actualizar orden de salida
      if (outputOrderId != null) {
        // Determinar nuevo estado
        final allCompleted =
            updatedDetails.every((d) => d['line_status'] == 'Completado');
        final newStatus = allCompleted ? 'Completada' : 'En picking';
        final observationsText = allCompleted ? 'Completo' : 'Parcial';

        final outputUpdateData = FormData.fromMap({
          'code': _outputOrderInfo?['code'] ?? '',
          'status': newStatus,
          'type': 'Consumo interno',
          'destination': _outputOrderInfo?['destination'] ?? '',
          'observations': 'Alistamiento ejecutado - $observationsText',
        });

        try {
          await GetHttpClientCustom().putDio(
            context: context,
            urlPath: 'api/v1/sga/output/orders/$outputOrderId',
            jsonData: outputUpdateData,
            loader: false,
          );
        } catch (e) {}
      }

      if (mounted) {
        _showSnackBarSafe('Consumo interno registrado exitosamente',
            isError: false);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        _showSnackBarSafe('Error al procesar consumo interno: ${e.toString()}');
      }
    }
  }

  handleSubmit() async {
    // Si es consumo, usar función específica
    if (_movementType == 'consumo') {
      await _handleSubmitConsumo();
      return;
    }

    // Lógica para enviar el formulario para otros tipos de movimiento
    // final FormData form =
    final dictionaryForm = {
      'traslado': FormData.fromMap({
        'id_warehouse_to': _step1Warehouse,
        'id_warehouse_from': _selectedOption,
        'vehicle_plate': _plateController.text.trim(),
        'datetime': _dateController.text.trim(),
        'articles': _pickedItems
            .map((e) => {
                  'id': (e as Map)['article_id'],
                  'quantity': (e as Map)['quantity'] ?? 0,
                  'location_inner_id': (e as Map)['location_inner_id'],
                })
            .toList(),
        'status_id': 1,
        'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
      }),
      'traslado_interno': FormData.fromMap({
        'id_warehouse_from': _step1Warehouse,
        'id_warehouse_to': _step1Warehouse,
        'id_location_inner_to': _locationInner,
        'articles': _pickedItems
            .map((e) => {
                  'id': (e as Map)['article_id'],
                  'quantity': (e as Map)['quantity'] ?? 0,
                  'location_inner_id': (e as Map)['location_inner_id'],
                })
            .toList(),
        'status_id': 1,
        'datetime': DateTime.now().toIso8601String(),
        'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
      })
    };
    final dictionaryPath = {
      'traslado': 'api/v1/sga/articles/transfers/create/moving/articles',
      'traslado_interno':
          'api/v1/sga/articles/transfers/create/moving/articles/inner',
    };
    final form = dictionaryForm[_movementType];
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: dictionaryPath[_movementType], // ajustar si aplica
        jsonData: form,
      );
      if (mounted) {
        _showSnackBarSafe('Formulario enviado correctamente', isError: false);
        Navigator.of(context).pop(); // Volver a la pantalla anterior
      }
    } on DioException catch (e) {
      if (mounted) {
        _showSnackBarSafe(errorMessage(e));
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
        final list = List<Map<String, dynamic>>.from(data).map((e) {
          return {
            ...e,
            'stock_quantity_from_q': e['stock_quantity'] ?? 0,
          };
        }).toList();
        setState(() {
          _pickedItems.clear();
          _savedByWarehouse = list;
          _savedList = list;
          _scannedByIndex.clear();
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
      if (mounted) {
        _showSnackBarSafe('No se encontraron artículos');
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

  void _onArticleSearchChangedLocal(String v) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      setState(() {
        _savedList = _savedByWarehouse!
            .where((e) {
              final article = e['article'];
              final name = (article is Map)
                  ? (article['short_desc']?.toString() ?? '')
                  : '';
              return name.toLowerCase().contains(v.trim().toLowerCase());
            })
            .map((e) => e)
            .toList();
      });
    });
  }

  @override
  void dispose() {
    _articleSearchController.dispose();
    _dateController.dispose();
    _plateController.dispose();
    for (final c in _rowControllers.values) {
      c.dispose();
    }
    for (final c in _descRowControllers.values) {
      c.dispose();
    }
    _debounce?.cancel();
    super.dispose();
  }

  handleGetArticlesByWarehouseAndLocation() async {
    try {
      final endpoint = 'api/v1/sga/warehouses/stocks/articles/$_step1Warehouse';
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: endpoint,
        loader: true,
      );
      final List<dynamic> data = res['data'];
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(data)
            .where((e) => e['location_inner_id'] != _locationInner)
            .map((e) {
          return {
            ...e,
            'stock_quantity_from_q': e['stock_quantity'] ?? 0,
          };
        }).toList();
        setState(() {
          _pickedItems.clear();
          _savedByWarehouse = list;
          _savedList = list;
          _scannedByIndex.clear();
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
        _showSnackBarSafe('No se encontraron artículos');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        Stepper(
          physics: NeverScrollableScrollPhysics(),
          key: ValueKey(
              'stepper_$_movementType'), // Forzar reconstrucción completa cuando cambia el tipo
          currentStep: _currentStep,
          onStepContinue: () async {
            if (_currentStep == 0) {
              if (_movementType == 'traslado') {
                if (_dateController.text.trim().isEmpty) {
                  _showSnackBarSafe('Seleccione fecha estimada de envío');
                  return;
                }
                if (_step1Warehouse == null) {
                  _showSnackBarSafe('Seleccione almacén de traslado');
                  return;
                }
                setState(() => _currentStep = 1);
              } else if (_movementType == 'traslado_interno') {
                await handleGetArticlesByWarehouseAndLocation();
                setState(() => _currentStep = 1);
              } else if (_movementType == 'consumo') {
                if (_step1Warehouse == null) {
                  _showSnackBarSafe('Seleccione almacén');
                  return;
                }
                // Cargar órdenes de picking y tipo de movimiento antes de avanzar
                setState(() => _loadingPickingOrders = true);
                try {
                  await _fetchMovementTypeSalida();
                  await _fetchPickingOrders(_step1Warehouse);
                } catch (e) {
                  if (mounted) {
                    _showSnackBarSafe('Error al cargar datos: ${e.toString()}');
                    setState(() => _loadingPickingOrders = false);
                    return;
                  }
                }
                if (mounted) {
                  setState(() => _currentStep = 1);
                }
              }
            } else if (_currentStep == 1) {
              if (_movementType == 'consumo') {
                // Validar selección de orden de picking
                if (_selectedPickingOrder == null) {
                  _showSnackBarSafe('Seleccione una orden de picking');
                  return;
                }
                // Cargar detalles de la orden seleccionada
                await _loadPickingOrderDetails(_selectedPickingOrder);
                setState(() => _currentStep = 2);
              } else {
                // Flujo normal para traslado
                if (_pickedItems.isEmpty) {
                  _showSnackBarSafe('Debe recoger al menos un artículo');
                  return;
                }
                setState(() => _currentStep = 2);
              }
            } else if (_currentStep == 2) {
              if (_movementType == 'consumo') {
                if (_pickedItems.isEmpty) {
                  _showSnackBarSafe('Debe recoger al menos un artículo');
                  return;
                }
                setState(() => _currentStep = 3);
              } else {
                handleSubmit();
              }
            } else if (_currentStep == 3) {
              // Último paso para consumo interno
              handleSubmit();
            }
          },
          onStepCancel: () {
            if (_currentStep == 0) {
              Navigator.of(context).maybePop();
            } else {
              setState(() => _currentStep -= 1);
            }
          },
          steps: [
            Step(
              title: const Text('Tipo movimiento'),
              isActive: _currentStep >= 0,
              state: _currentStep > 0 ? StepState.complete : StepState.indexed,
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Seleccione tipo de movimiento'),
                    RadioListTile<String>(
                        title: const Text('Traslado a otro almacén'),
                        value: 'traslado',
                        groupValue: _movementType,
                        onChanged: null
                        // (v) {
                        //   if (v == null) return;
                        //   setState(() => _movementType = v);
                        // },
                        ),
                    // RadioListTile<String>(
                    //   title: const Text('Traslado dentro del mismo almacén'),
                    //   value: 'traslado_interno',
                    //   groupValue: _movementType,
                    //   onChanged: (v) {
                    //     if (v == null) return;
                    //     setState(() => _movementType = v);
                    //   },
                    // ),
                    RadioListTile<String>(
                      title: const Text('Consumo'),
                      value: 'consumo',
                      groupValue: _movementType,
                      onChanged: (v) {
                        if (v == null || v != 'consumo') {
                          return;
                        }
                        // Usar Future.microtask para evitar bloqueos durante el build
                        Future.microtask(() {
                          if (!mounted) {
                            return;
                          }
                          try {
                            setState(() {
                              _currentStep = 0;
                              _movementType = v;
                              // Resetear variables de consumo interno
                              _selectedPickingOrder = null;
                              _pickingOrderDetails = null;
                              _pickedItems.clear();
                              _savedList = [];
                              _scannedByIndex.clear();
                              _outputOrderInfo = null;
                              _step1Warehouse = null;
                              _pickingOrders = [];
                              _loadingPickingOrders = false;
                            });
                          } catch (_) {}
                        });
                      },
                    ),
                    if (_movementType == 'traslado_interno') ...[
                      // const SizedBox(height: 12),
                      // _loadingOptions
                      //     ? const LinearProgressIndicator()
                      //     : SelectComponent(
                      //         label: 'Almacén origen *',
                      //         items: _buildItems(_apiOptions),
                      //         value: _step1Warehouse,
                      //         onChanged: (v) {
                      //           setState(() {
                      //             _locationInner = null;
                      //             _step1Warehouse = v;
                      //             _pickedItems.clear();
                      //             _selectedOption = null;
                      //             _savedList = [];
                      //             // if (_selectedOption == _step1Warehouse) {
                      //             //   _selectedOption = null;
                      //             //   _savedList = [];
                      //             //   _pickedItems.clear();
                      //             // }
                      //           });
                      //         },
                      //       ),
                      // const SizedBox(height: 12),
                      // _loadingOptions && _step1Warehouse == null
                      //     ? SizedBox.shrink()
                      //     : SelectComponent(
                      //         label: 'Ubicación destino interna',
                      //         items: _buildItemsInner(_apiOptions),
                      //         value: _locationInner,
                      //         onChanged: (v) {
                      //           setState(() {
                      //             _locationInner = v;
                      //             if (_selectedOption == _locationInner) {
                      //               _selectedOption = null;
                      //               _savedList = [];
                      //               _pickedItems.clear();
                      //             }
                      //           });
                      //         },
                      //       ),
                      const SizedBox(height: 12),
                      const Text(
                          'Escanear los artículos a trasladar dentro del almacén:'),
                      const SizedBox(height: 12),
                      QrScannerComponent(
                        onIncidentsScanned: (incidents) {
                          print('incidents: $incidents');
                        },
                      )
                    ],
                    if (_movementType == 'traslado') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _dateController,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Fecha estimada de envío *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onTap: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: now,
                            firstDate: now,
                            lastDate: DateTime(now.year + 2),
                          );
                          if (picked != null) {
                            _dateController.text =
                                picked.toIso8601String().split('T').first;
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _plateController,
                        decoration: const InputDecoration(
                          labelText: 'Matrícula del vehículo',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _loadingOptions
                          ? const LinearProgressIndicator()
                          : SelectComponent(
                              label: 'Almacén que recibe el traslado *',
                              items: _buildItems(_apiOptions),
                              value: _step1Warehouse,
                              onChanged: (v) {
                                setState(() {
                                  _step1Warehouse = v;
                                  if (_selectedOption == _step1Warehouse) {
                                    _selectedOption = null;
                                    _savedList = [];
                                    _pickedItems.clear();
                                  }
                                });
                              },
                            ),
                    ],
                    // FASE 2: Selector de almacén para consumo interno
                    Builder(
                      builder: (context) {
                        return const SizedBox.shrink();
                      },
                    ),
                    if (_movementType == 'consumo') ...[
                      Builder(
                        builder: (context) {
                          try {
                            if (_loadingOptions) {
                              return const SizedBox(
                                  height: 12, child: LinearProgressIndicator());
                            }
                            if (_apiOptions.isEmpty) {
                              return const SizedBox(
                                  height: 12,
                                  child: Text('Cargando almacenes...'));
                            }
                            final items = _buildItems(_apiOptions);
                            return Padding(
                              padding: const EdgeInsets.only(top: 12.0),
                              child: SelectComponent(
                                label: 'Almacén *',
                                items: items,
                                value: _step1Warehouse,
                                onChanged: (v) {
                                  try {
                                    setState(() {
                                      _step1Warehouse = v;
                                      // Limpiar datos relacionados
                                      _selectedPickingOrder = null;
                                      _pickingOrderDetails = null;
                                      _pickedItems.clear();
                                      _savedList = [];
                                      _scannedByIndex.clear();
                                      _outputOrderInfo = null;
                                      _pickingOrders = [];
                                      _loadingPickingOrders = false;
                                    });
                                  } catch (_) {}
                                  // NO cargar automáticamente - se cargará cuando avance al siguiente paso
                                },
                              ),
                            );
                          } catch (e) {
                            return Text('Error: $e');
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // FASE 3.3: Step para seleccionar orden de picking (solo consumo)
            if (_movementType == 'consumo')
              Step(
                title: const Text('Seleccionar orden de picking'),
                isActive: _currentStep >= 1,
                state:
                    _currentStep > 1 ? StepState.complete : StepState.indexed,
                content: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_outputOrderInfo != null) ...[
                        Card(
                          color: Colors.blue.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Orden de salida: ${_outputOrderInfo!['code'] ?? 'N/A'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                if (_outputOrderInfo!['destination'] != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4.0),
                                    child: Text(
                                        'Destino: ${_outputOrderInfo!['destination']}'),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 12),
                      Builder(
                        builder: (context) {
                          if (_loadingPickingOrders) {
                            return const LinearProgressIndicator();
                          }

                          if (_pickingOrders.isEmpty) {
                            return const Text(
                                'No hay órdenes de picking disponibles');
                          }

                          return SelectComponent(
                            label: 'Orden de picking *',
                            items: _pickingOrders.map((order) {
                              final code = order['code'] ?? 'N/A';
                              final observations = order['observations'] ?? '';
                              final id = order['id'];
                              return DropdownMenuItem(
                                value: id,
                                child: Text(
                                    '$code${observations.isNotEmpty ? ' - $observations' : ''}'),
                              );
                            }).toList(),
                            value: _selectedPickingOrder,
                            onChanged: (v) {
                              if (!mounted || v == null) {
                                return;
                              }
                              setState(() {
                                _selectedPickingOrder = v;
                                _pickingOrderDetails = null;
                                _pickedItems.clear();
                                _savedList = [];
                                _scannedByIndex.clear();
                                _outputOrderInfo = null;
                              });
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            Step(
              title: const Text('Picking artículos'),
              isActive: _currentStep >= (_movementType == 'consumo' ? 2 : 1),
              state: _currentStep > 1
                  ? StepState.complete
                  : (_pickedItems.isNotEmpty
                      ? StepState.editing
                      : StepState.indexed),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _loadingOptions
                        ? const LinearProgressIndicator()
                        : Column(
                            children: [
                              _movementType == 'traslado'
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        SelectComponent(
                                          label: 'Seleccionar almacén origen',
                                          items: _buildItems(
                                              _apiOptions.where((o) {
                                            if (_step1Warehouse == null)
                                              return true;
                                            if (o is Map) {
                                              final id = o['id'] ??
                                                  o['value'] ??
                                                  o['code'] ??
                                                  o;
                                              return id != _step1Warehouse;
                                            }
                                            return o != _step1Warehouse;
                                          }).toList()),
                                          value: _selectedOption,
                                          onChanged: (v) async {
                                            setState(() {
                                              _selectedOption = v;
                                            });
                                          },
                                          validator: (v) =>
                                              v == null ? 'Requerido' : null,
                                        ),
                                        const SizedBox(height: 12),
                                        if (_selectedOption != null)
                                          TextField(
                                            controller:
                                                _articleSearchController,
                                            decoration: const InputDecoration(
                                              labelText: 'Buscar artículo',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                            onChanged: _onArticleSearchChanged,
                                          ),
                                      ],
                                    )
                                  : SizedBox.shrink(),
                              _movementType == 'traslado_interno'
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        TextField(
                                          controller: _articleSearchController,
                                          decoration: const InputDecoration(
                                            labelText: 'Buscar artículo',
                                            border: OutlineInputBorder(),
                                            isDense: true,
                                          ),
                                          onChanged:
                                              _onArticleSearchChangedLocal,
                                        ),
                                      ],
                                    )
                                  : SizedBox.shrink(),
                            ],
                          ),
                    const SizedBox(height: 12),
                    Builder(
                      builder: (context) {
                        if (_savedList.isEmpty) {
                          if (_movementType == 'consumo' &&
                              _selectedPickingOrder != null) {
                            return const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Text('Cargando artículos de la orden...'),
                            );
                          }
                          return const SizedBox.shrink();
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Información de orden de picking para consumo
                            if (_movementType == 'consumo' &&
                                _pickingOrderDetails != null) ...[
                              Card(
                                color: Colors.blue.shade50,
                                child: Padding(
                                  padding: const EdgeInsets.all(12.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Orden de picking: ${_pickingOrderDetails!['code'] ?? 'N/A'}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      if (_outputOrderInfo != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                            'Orden de salida: ${_outputOrderInfo!['code'] ?? 'N/A'}'),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            // Campo de búsqueda para consumo
                            if (_movementType == 'consumo')
                              TextField(
                                controller: _articleSearchController,
                                decoration: const InputDecoration(
                                  labelText: 'Buscar artículo',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    _articleSearchQuery = value.toLowerCase();
                                  });
                                },
                              ),
                            if (_movementType == 'consumo')
                              const SizedBox(height: 12),
                            const Text('Artículos disponibles'),
                            const SizedBox(height: 8),
                            Column(
                              children: List.generate(_savedList.length, (i) {
                                final item = _savedList[i];
                                final article = item['article'];
                                final name = (article is Map)
                                    ? (article['short_desc']?.toString() ?? '')
                                    : '';

                                // Filtrar por búsqueda si es consumo
                                if (_movementType == 'consumo' &&
                                    _articleSearchQuery.isNotEmpty) {
                                  if (!name
                                      .toLowerCase()
                                      .contains(_articleSearchQuery)) {
                                    return const SizedBox.shrink();
                                  }
                                }

                                final saved =
                                    int.tryParse('${item['stock_quantity']}') ??
                                        0;
                                final requestedQty =
                                    item['requested_quantity'] ?? 0;
                                final pickedQty = item['picked_quantity'] ?? 0;
                                final remainingQty =
                                    item['remaining_quantity'] ?? 0;
                                final articleId =
                                    (article is Map) ? article['id'] : null;
                                final selectedIndex = _pickedItems.indexWhere(
                                  (e) {
                                    if (e['article_id'] != articleId) {
                                      return false;
                                    }
                                    if (_movementType == 'consumo') {
                                      return e['picking_detail_id'] ==
                                          item['picking_detail_id'];
                                    }
                                    return true;
                                  },
                                );
                                final selectedQty = selectedIndex >= 0
                                    ? (_pickedItems[selectedIndex]
                                            ['quantity'] ??
                                        0)
                                    : 0;

                                final ctrl = _rowControllers[i] ??
                                    TextEditingController(
                                        text: (remainingQty < saved
                                                ? remainingQty
                                                : saved)
                                            .toString());
                                _rowControllers[i] = ctrl;
                                final descCtrl = _descRowControllers[i] ??
                                    TextEditingController();
                                _descRowControllers[i] = descCtrl;

                                // Calcular cantidad máxima permitida
                                final maxQty =
                                    remainingQty < saved ? remainingQty : saved;
                                final scanned = _scannedByIndex[i] ?? false;
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Card(
                                    color: remainingQty <= 0
                                        ? Colors.grey.shade200
                                        : null,
                                    child: Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          // Nombre + datos del artículo (todo debajo del nombre)
                                          Text(
                                            name.toUpperCase(),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold),
                                          ),
                                          const SizedBox(height: 8),
                                          if (_movementType == 'consumo') ...[
                                            Text('Solicitado: $requestedQty'),
                                            const SizedBox(height: 4),
                                          ],
                                          Text(
                                              'Ubicación: ${item['location_name'] ?? 'N/A'}'),
                                          const SizedBox(height: 24),
                                          Text(
                                            'Disponible: $saved',
                                            style: TextStyle(
                                                color: Colors.black,
                                                fontWeight: FontWeight.bold),
                                          ),
                                          if (selectedQty > 0) ...[
                                            Text(
                                              'Cantidad de artículos recogidos: $selectedQty',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    requestedQty == selectedQty
                                                        ? Colors.green
                                                        : Colors.red,
                                              ),
                                            ),
                                            // TextButton(
                                            //   onPressed: () {
                                            //     showDialog(
                                            //       context: context,
                                            //       builder: (context) {
                                            //         return AlertDialog(
                                            //           title: const Text(
                                            //               'Confirmar escaneo'),
                                            //           content: Column(
                                            //             mainAxisSize:
                                            //                 MainAxisSize.min,
                                            //             children: [
                                            //               QrScannerComponent(
                                            //                   onIncidentsScanned:
                                            //                       (incidents) {
                                            //                 print(
                                            //                     'incidents: $incidents');
                                            //               }),
                                            //             ],
                                            //           ),
                                            //           actions: [
                                            //             TextButton(
                                            //               onPressed: () {
                                            //                 Navigator.of(
                                            //                         context)
                                            //                     .pop();
                                            //               },
                                            //               child:
                                            //                   const Text('No'),
                                            //             ),
                                            //             TextButton(
                                            //               onPressed: () {
                                            //                 setState(() {
                                            //                   _scannedByIndex[
                                            //                       i] = !scanned;
                                            //                 });
                                            //                 Navigator.of(
                                            //                         context)
                                            //                     .pop();
                                            //               },
                                            //               child:
                                            //                   const Text('Sí'),
                                            //             ),
                                            //           ],
                                            //         );
                                            //       },
                                            //     );
                                            //     // setState(() {
                                            //     //   _scannedByIndex[i] = !scanned;
                                            //     // });
                                            //   },
                                            //   child: Text(
                                            //     scanned
                                            //         ? 'Activo recogido escaneado'
                                            //         : 'Escanear activo recogido',
                                            //     style: TextStyle(
                                            //         color: scanned
                                            //             ? Colors.green
                                            //             : Colors.red),
                                            //   ),
                                            // ),
                                          ],

                                          // Campo cantidad debajo de los datos
                                          const SizedBox(height: 12),
                                          TextField(
                                            controller: ctrl,
                                            keyboardType: TextInputType.number,
                                            inputFormatters: [
                                              FilteringTextInputFormatter
                                                  .digitsOnly
                                            ],
                                            decoration: const InputDecoration(
                                              isDense: true,
                                              border: OutlineInputBorder(),
                                              labelText: 'Cantidad',
                                            ),
                                            onChanged: (v) {
                                              final n = int.tryParse(v) ?? 0;
                                              // Validar que no exceda lo permitido
                                              if (n > maxQty) {
                                                ctrl.text = maxQty.toString();
                                                ctrl.selection =
                                                    TextSelection.fromPosition(
                                                  TextPosition(
                                                      offset: ctrl.text.length),
                                                );
                                                _showSnackBarSafe(
                                                  'La cantidad no puede exceder $maxQty (pendiente: $remainingQty, disponible: $saved)',
                                                );
                                              }
                                            },
                                          ),

                                          // Botón recoger debajo del campo cantidad
                                          const SizedBox(height: 10),
                                          requestedQty == selectedQty
                                              ? SizedBox.shrink()
                                              : SizedBox(
                                                  width: double.infinity,
                                                  child: ElevatedButton(
                                                    onPressed: remainingQty <= 0
                                                        ? null
                                                        : () {
                                                            final qty =
                                                                int.tryParse(ctrl
                                                                        .text) ??
                                                                    0;
                                                            if (qty <= 0) {
                                                              _showSnackBarSafe(
                                                                  'Cantidad inválida');
                                                              return;
                                                            }
                                                            if (qty > maxQty) {
                                                              _showSnackBarSafe(
                                                                  'La cantidad no puede exceder $maxQty');
                                                              return;
                                                            }
                                                            if (requestedQty <
                                                                selectedQty +
                                                                    qty) {
                                                              _showSnackBarSafe(
                                                                  'La cantidad no puede exceder a lo pedido ($requestedQty)');
                                                              return;
                                                            }
                                                            final articleId =
                                                                (article is Map)
                                                                    ? article[
                                                                        'id']
                                                                    : null;
                                                            final existingIndex =
                                                                _pickedItems.indexWhere((e) =>
                                                                    e['article_id'] ==
                                                                        articleId &&
                                                                    e['picking_detail_id'] ==
                                                                        item[
                                                                            'picking_detail_id']);
                                                            setState(() {
                                                              if (existingIndex >=
                                                                  0) {
                                                                print(
                                                                    'existingIndex: $_pickedItems');
                                                                final itemsPickedsWithSameArticle = _pickedItems
                                                                    .where((e) =>
                                                                        e['article_id'] ==
                                                                        articleId)
                                                                    .toList();

                                                                _pickedItems[
                                                                        existingIndex][
                                                                    'quantity'] = _pickedItems[
                                                                            existingIndex]
                                                                        [
                                                                        'quantity'] +
                                                                    qty;
                                                              } else {
                                                                _pickedItems
                                                                    .add({
                                                                  'article_id':
                                                                      articleId,
                                                                  'name': name,
                                                                  'quantity':
                                                                      qty,
                                                                  'warehouse_id':
                                                                      _step1Warehouse,
                                                                  'stock_quantity_from_q':
                                                                      item[
                                                                          'stock_quantity_from_q'],
                                                                  'location_inner_id':
                                                                      item[
                                                                          'location_inner_id'],
                                                                  'origin_id': item[
                                                                      'origin_id'],
                                                                  'picking_detail_id':
                                                                      item[
                                                                          'picking_detail_id'],
                                                                  'requested_quantity':
                                                                      requestedQty,
                                                                  'picked_quantity':
                                                                      pickedQty,
                                                                  'remaining_quantity':
                                                                      remainingQty,
                                                                  'id_incident':
                                                                      item[
                                                                          'id_incident'],
                                                                });
                                                              }
                                                              // Descontar de disponible local
                                                              final newAvailable =
                                                                  saved - qty;
                                                              item['stock_quantity'] =
                                                                  newAvailable <
                                                                          0
                                                                      ? 0
                                                                      : newAvailable;
                                                              ctrl.text = item[
                                                                      'stock_quantity']
                                                                  .toString();
                                                            });
                                                            _showSnackBarSafe(
                                                                'Artículo agregado',
                                                                isError: false);
                                                          },
                                                    child:
                                                        const Text('Recoger'),
                                                  ),
                                                ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }).where((widget) {
                                // Filtrar SizedBox vacíos que se generan cuando el artículo no pasa el filtro de búsqueda
                                if (widget is SizedBox &&
                                    widget.child == null) {
                                  return false;
                                }
                                return true;
                              }).toList(),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            Step(
              title: const Text('Resumen'),
              isActive: _currentStep >= (_movementType == 'consumo' ? 3 : 2),
              state: _currentStep > (_movementType == 'consumo' ? 3 : 2)
                  ? StepState.complete
                  : (_currentStep == (_movementType == 'consumo' ? 3 : 2)
                      ? StepState.editing
                      : StepState.indexed),
              content: SingleChildScrollView(
                child: _pickedItems.isEmpty
                    ? const Text('No hay artículos recogidos')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Información de orden de salida para consumo
                          if (_movementType == 'consumo' &&
                              _outputOrderInfo != null) ...[
                            Card(
                              color: Colors.blue.shade50,
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Orden de salida: ${_outputOrderInfo!['code'] ?? 'N/A'}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    if (_outputOrderInfo!['destination'] !=
                                        null)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(top: 4.0),
                                        child: Text(
                                            'Destino: ${_outputOrderInfo!['destination']}'),
                                      ),
                                    if (_pickingOrderDetails != null)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(top: 4.0),
                                        child: Text(
                                            'Orden de picking: ${_pickingOrderDetails!['code'] ?? 'N/A'}'),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          // Información de almacén
                          if (_movementType == 'consumo') ...[
                            Text('Almacén: ${_apiOptions.firstWhere((o) {
                                  final id = (o is Map)
                                      ? (o['id'] ??
                                          o['value'] ??
                                          o['code'] ??
                                          o)
                                      : o;
                                  return id == _step1Warehouse;
                                }, orElse: () => {
                                      'name': _step1Warehouse
                                    })['name'] ?? _step1Warehouse}'),
                            const SizedBox(height: 8),
                          ] else if (_movementType == 'traslado')
                            Text(
                                'Almacén traslado: ${_apiOptions.firstWhere((o) {
                                      final id = (o is Map)
                                          ? (o['id'] ??
                                              o['value'] ??
                                              o['code'] ??
                                              o)
                                          : o;
                                      return id == _step1Warehouse;
                                    }, orElse: () => {
                                          'name': _step1Warehouse
                                        })['name'] ?? _step1Warehouse}'),
                          const SizedBox(height: 8),
                          Text('Artículos distintos: ${_pickedItems.length}'),
                          Text(
                              'Total unidades: ${_pickedItems.fold<int>(0, (p, e) => p + ((e['quantity'] as int?) ?? 0))}'),
                          const SizedBox(height: 12),
                          ..._pickedItems.map((e) => Card(
                                child: ListTile(
                                  dense: true,
                                  title: Text(e['name'] ?? ''),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                          'ID: ${e['article_id']} | Cantidad: ${e['quantity']}'),
                                      if (_movementType == 'consumo' &&
                                          e['requested_quantity'] != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                            'Solicitado: ${e['requested_quantity']} | Ya recogido: ${e['picked_quantity'] ?? 0}'),
                                      ],
                                    ],
                                  ),
                                  trailing: TextButton(
                                    onPressed: () {
                                      setState(() {
                                        try {
                                          final int qty =
                                              (e['quantity'] as int?) ?? 0;
                                          final whId = e['warehouse_id'];

                                          // Buscar el artículo en _savedList para devolver el stock
                                          final idx =
                                              _savedList.indexWhere((it) {
                                            if (_movementType == 'consumo') {
                                              return it['picking_detail_id'] ==
                                                  e['picking_detail_id'];
                                            } else {
                                              final a = it['article'];
                                              final id =
                                                  (a is Map) ? a['id'] : null;
                                              return id == e['article_id'];
                                            }
                                          });

                                          if (idx >= 0) {
                                            final current = int.tryParse(
                                                    '${_savedList[idx]['stock_quantity']}') ??
                                                0;
                                            final newVal = current + qty;
                                            _savedList[idx]['stock_quantity'] =
                                                newVal;
                                            final c = _rowControllers[idx];
                                            if (c != null)
                                              c.text = newVal.toString();
                                          }

                                          // Remover de _pickedItems
                                          if (_movementType == 'consumo') {
                                            _pickedItems.removeWhere((x) =>
                                                x['article_id'] ==
                                                    e['article_id'] &&
                                                x['picking_detail_id'] ==
                                                    e['picking_detail_id']);
                                          } else {
                                            _pickedItems.removeWhere((x) =>
                                                x['article_id'] ==
                                                    e['article_id'] &&
                                                x['warehouse_id'] == whId);
                                          }
                                        } catch (err) {}
                                      });
                                      _showSnackBarSafe('Artículo removido',
                                          isError: false);
                                    },
                                    child: const Text('Quitar'),
                                  ),
                                ),
                              )),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ],
      goBack: true,
      codeTitle: 'Picking SGA',
      listWidgetBaseAppBar: [],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
