import 'package:dio/dio.dart';
import 'dart:async';
import 'dart:convert';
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
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  Timer? _debounce;
  int _currentStep = 0;
  String _movementType = 'traslado';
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
    print('[CONSUMO DEBUG] initState: Iniciando widget');
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      print('[CONSUMO DEBUG] initState: PostFrameCallback ejecutado');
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
          ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(message));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(message));
        }
      } catch (e) {
        // Ignorar errores de SnackBar si el widget ya no está montado
        print('Error al mostrar SnackBar: $e');
      }
    });
  }

  Future<void> _fetchOptions() async {
    print('[CONSUMO DEBUG] _fetchOptions: Iniciando carga de almacenes');
    setState(() => _loadingOptions = true);
    try {
      print('[CONSUMO DEBUG] _fetchOptions: Haciendo llamada HTTP');
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/warehouses/list', // ajustar si aplica
      );
      print('[CONSUMO DEBUG] _fetchOptions: Respuesta recibida, procesando datos');
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      print('[CONSUMO DEBUG] _fetchOptions: Datos procesados, cantidad: ${data.length}');
      setState(() {
        _apiOptions = data;
      });
      print('[CONSUMO DEBUG] _fetchOptions: setState completado');
    } catch (e) {
      print('[CONSUMO DEBUG] _fetchOptions: ERROR - $e');
      if (mounted) {
        _showSnackBarSafe('No se pudieron cargar las opciones');
      }
    } finally {
      if (mounted) {
        print('[CONSUMO DEBUG] _fetchOptions: Finalizando, mounted: $mounted');
        setState(() => _loadingOptions = false);
      }
    }
  }

  // FASE 3.1: Función para cargar órdenes de picking (SIMPLIFICADA)
  Future<void> _fetchPickingOrders(int warehouseId) async {
    if (!mounted) return;
    
    print('[CONSUMO DEBUG] _fetchPickingOrders: Iniciando, warehouseId: $warehouseId');
    
    try {
      print('[CONSUMO DEBUG] _fetchPickingOrders: Haciendo llamada HTTP');
      // Método simplificado: obtener todas las órdenes de picking de tipo output
      // y filtrar por estado. La verificación del tipo de orden de salida se hará
      // cuando el usuario seleccione una orden específica
      // Intentar primero sin paginate, si falla usar paginate=0
      dynamic res;
      try {
        res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/sga/picking/orders/list',
          loader: true, // Mostrar loader para que el usuario sepa que está cargando
        );
      } catch (e) {
        print('[CONSUMO DEBUG] _fetchPickingOrders: Error con endpoint sin paginate, intentando con paginate=0: $e');
        res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/sga/picking/orders/list?paginate=0',
          loader: true,
        );
      }
      
      if (!mounted) {
        print('[CONSUMO DEBUG] _fetchPickingOrders: Widget desmontado después de HTTP');
        return;
      }
      
      print('[CONSUMO DEBUG] _fetchPickingOrders: Respuesta recibida, tipo: ${res.runtimeType}');
      
      // Verificar si la respuesta es un error HTML
      if (res is String && res.contains('<!doctype html>')) {
        print('[CONSUMO DEBUG] _fetchPickingOrders: ERROR - Respuesta HTML recibida (error del servidor)');
        if (mounted) {
          setState(() => _loadingPickingOrders = false);
          _showSnackBarSafe('Error del servidor al cargar órdenes de picking. Por favor, intente más tarde.');
        }
        return;
      }
      
      final List<dynamic> data = (res is Map && res['data'] is Map && res['data']['data'] is List)
          ? res['data']['data']
          : (res is Map && res['data'] is List)
              ? res['data']
              : (res is List ? res : []);
      
      print('[CONSUMO DEBUG] _fetchPickingOrders: Datos extraídos, cantidad: ${data.length}');
      
      // Log de las órdenes para debug
      for (int i = 0; i < data.length; i++) {
        final order = data[i];
        print('[CONSUMO DEBUG] _fetchPickingOrders: Orden $i - origin_type: ${order['origin_type']}, observations: ${order['observations']}, code: ${order['code']}');
      }
      
      // Filtrar órdenes: origin_type="output" y que tengan "Consumo interno" en observations
      // El estado se verificará cuando se seleccione la orden (consultando la orden de salida asociada)
      final filtered = data.where((order) {
        final originType = order['origin_type']?.toString().toLowerCase();
        final observations = order['observations']?.toString().toLowerCase() ?? '';
        final code = order['code'] ?? 'N/A';
        print('[CONSUMO DEBUG] _fetchPickingOrders: Evaluando orden $code - origin_type: "$originType", observations: "$observations"');
        final matches = originType == 'output' && 
               observations.contains('consumo interno');
        print('[CONSUMO DEBUG] _fetchPickingOrders: Orden $code - ¿Cumple filtro?: $matches');
        return matches;
      }).toList();
      
      print('[CONSUMO DEBUG] _fetchPickingOrders: Órdenes filtradas, cantidad: ${filtered.length}');
      
      if (mounted) {
        setState(() {
          _pickingOrders = filtered.cast<Map<String, dynamic>>();
          _loadingPickingOrders = false;
        });
        print('[CONSUMO DEBUG] _fetchPickingOrders: Estado actualizado, _pickingOrders.length: ${_pickingOrders.length}');
      }
    } catch (e, stackTrace) {
      print('[CONSUMO DEBUG] _fetchPickingOrders: ERROR - $e');
      print('[CONSUMO DEBUG] _fetchPickingOrders: StackTrace: $stackTrace');
      if (mounted) {
        setState(() => _loadingPickingOrders = false);
        _showSnackBarSafe('No se pudieron cargar las órdenes de picking: ${e.toString()}');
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
      
      final List<dynamic> data = (res is Map && res['data'] is Map && res['data']['data'] is List)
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
        print('No se encontró tipo de movimiento de salida');
      }
    } catch (e) {
      print('Error al obtener tipo de movimiento: $e');
    }
  }

  // FASE 4.1: Cargar detalles de orden de picking
  Future<void> _loadPickingOrderDetails(int orderId) async {
    if (!mounted) return;
    
    print('[CONSUMO DEBUG] _loadPickingOrderDetails: Iniciando, orderId: $orderId');
    
    try {
      print('[CONSUMO DEBUG] _loadPickingOrderDetails: Haciendo llamada HTTP');
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/picking/orders/$orderId',
        loader: true,
      );
      
      print('[CONSUMO DEBUG] _loadPickingOrderDetails: Respuesta recibida, tipo: ${res.runtimeType}');
      final orderData = res is Map && res['data'] is Map ? res['data'] : res;
      print('[CONSUMO DEBUG] _loadPickingOrderDetails: orderData procesado, tipo: ${orderData.runtimeType}');
      print('[CONSUMO DEBUG] _loadPickingOrderDetails: orderData keys: ${orderData is Map ? orderData.keys.toList() : 'No es Map'}');
      print('[CONSUMO DEBUG] _loadPickingOrderDetails: tiene details: ${orderData is Map && orderData['details'] != null}');
      if (orderData is Map && orderData['details'] != null) {
        print('[CONSUMO DEBUG] _loadPickingOrderDetails: details tipo: ${orderData['details'].runtimeType}');
        print('[CONSUMO DEBUG] _loadPickingOrderDetails: details length: ${(orderData['details'] as List).length}');
        if ((orderData['details'] as List).isNotEmpty) {
          print('[CONSUMO DEBUG] _loadPickingOrderDetails: Primer detalle: ${orderData['details'][0]}');
        }
      }
      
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
            print('Error al cargar orden de salida: $e');
          }
        }
      }
      
      if (mounted) {
        setState(() {
          _pickingOrderDetails = orderData is Map 
              ? Map<String, dynamic>.from(orderData) 
              : null;
        });
        
        // Cargar artículos de la orden
        final details = orderData['details'] as List? ?? [];
        print('[CONSUMO DEBUG] _loadPickingOrderDetails: Cantidad de detalles: ${details.length}');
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
    print('[CONSUMO] _loadArticlesFromPickingOrder: INICIO');
    print('[CONSUMO] _loadArticlesFromPickingOrder: _step1Warehouse: $_step1Warehouse');
    print('[CONSUMO] _loadArticlesFromPickingOrder: mounted: $mounted');
    print('[CONSUMO] _loadArticlesFromPickingOrder: details.length: ${details.length}');
    
    if (_step1Warehouse == null || !mounted) {
      print('[CONSUMO] _loadArticlesFromPickingOrder: ERROR - No se puede cargar - _step1Warehouse: $_step1Warehouse, mounted: $mounted');
      return;
    }
    
    if (details.isEmpty) {
      print('[CONSUMO] _loadArticlesFromPickingOrder: WARNING - No hay detalles en la orden');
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
          print('[CONSUMO] _loadArticlesFromPickingOrder: Widget desmontado, deteniendo bucle');
          break;
        }
        
        print('[CONSUMO] _loadArticlesFromPickingOrder: === Procesando detalle $i ===');
        print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle completo: $detail');
        
        final articleId = detail['article_id'];
        final originId = detail['origin_id'];
        final requestedQty = detail['requested_quantity'] ?? 0;
        final pickedQty = detail['picked_quantity'] ?? 0;
        final remainingQty = requestedQty - pickedQty;
        
        print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - article_id: $articleId');
        print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - origin_id: $originId');
        print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - requested: $requestedQty, picked: $pickedQty, remaining: $remainingQty');
        
        // Omitir si ya está completo
        if (remainingQty <= 0) {
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i OMITIDO (remainingQty <= 0)');
          continue;
        }
        
        // Buscar el artículo en el stock del almacén
        try {
          final article = detail['article'];
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - article presente: ${article != null}');
          
          if (article == null) {
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - ERROR: article es null');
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
              'article': {'id': articleId, 'code': '', 'short_desc': 'Artículo $articleId'},
            });
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Artículo agregado sin información completa');
            continue;
          }
          
          final articleCode = article['code'] ?? article['id']?.toString() ?? '';
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - articleCode: "$articleCode"');
          
          // Intentar consultar stock incluso si articleCode está vacío
          if (articleCode.isEmpty) {
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - articleCode vacío, agregando artículo sin stock');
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
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Artículo agregado sin stock (articleCode vacío)');
            continue;
          }
          
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Consultando stock para articleCode: $articleCode, warehouse: $_step1Warehouse');
          final stockRes = await GetHttpClientCustom().getDio(
            context: context,
            urlPath: 'api/v1/sga/warehouses/stocks/article/stock/$articleCode/warehouse/$_step1Warehouse',
            loader: false,
          );
          
          if (!mounted) {
            print('[CONSUMO] _loadArticlesFromPickingOrder: Widget desmontado después de consultar stock');
            break;
          }
          
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Respuesta stock recibida: ${stockRes.runtimeType}');
          final List<dynamic> stockData = stockRes['data'] ?? [];
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Stock encontrado: ${stockData.length} ubicaciones');
          
          if (stockData.isNotEmpty) {
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Primer stock item: ${stockData[0]}');
          }
          
          // Buscar el stock en la ubicación origen, o en cualquier ubicación si no hay en la específica
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Buscando stock en origin_id: $originId');
          dynamic stockItem = stockData.firstWhere(
            (s) => s['location_inner_id'] == originId,
            orElse: () => null,
          );
          
          // Si no hay stock en la ubicación específica, buscar en cualquier ubicación del almacén
          if (stockItem == null && stockData.isNotEmpty) {
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - No hay stock en origin_id, usando primera ubicación disponible');
            stockItem = stockData.first; // Tomar la primera ubicación disponible
          }
          
          if (stockItem != null) {
            final availableStock = stockItem['stock_quantity'] ?? 0;
            final actualLocationId = stockItem['location_inner_id'];
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Stock encontrado: $availableStock en location: $actualLocationId');
            
            // Agregar el artículo incluso si no hay stock (mostrará 0)
            final articleData = Map<String, dynamic>.from({
              ...Map<String, dynamic>.from(stockItem),
              'article_id': articleId,
              'requested_quantity': requestedQty,
              'picked_quantity': pickedQty,
              'remaining_quantity': remainingQty,
              'origin_id': originId, // Mantener el origin_id original de la orden
              'picking_detail_id': detail['id'],
              'stock_quantity_from_q': availableStock,
              'article': article,
            });
            articlesList.add(articleData);
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Artículo AGREGADO a la lista');
          } else {
            // Si no hay stock en ninguna ubicación, aún así agregar el artículo con stock 0
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - No hay stock en ninguna ubicación, agregando con stock 0');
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
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Artículo agregado sin stock');
          }
        } catch (e, stackTrace) {
          print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - ERROR al procesar: $e');
          print('[CONSUMO] _loadArticlesFromPickingOrder: StackTrace: $stackTrace');
          // Continuar con el siguiente artículo incluso si hay error
          // Intentar agregar el artículo con información mínima
          try {
            final article = detail['article'];
            articlesList.add({
              'article_id': articleId,
              'article': article ?? {'id': articleId, 'code': '', 'short_desc': 'Artículo $articleId'},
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
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - Artículo agregado después de error');
          } catch (e2) {
            print('[CONSUMO] _loadArticlesFromPickingOrder: Detalle $i - ERROR al agregar artículo después de error: $e2');
          }
        }
      }
      
      print('[CONSUMO] _loadArticlesFromPickingOrder: === FIN DEL BUCLE ===');
      print('[CONSUMO] _loadArticlesFromPickingOrder: Total artículos en articlesList: ${articlesList.length}');
      
      if (mounted) {
        print('[CONSUMO] _loadArticlesFromPickingOrder: Ejecutando setState...');
        setState(() {
          _pickedItems.clear();
          _savedByWarehouse = articlesList;
          _savedList = articlesList;
          _rowControllers.clear();
          _descRowControllers.clear();
          
          print('[CONSUMO] _loadArticlesFromPickingOrder: Inicializando controladores para ${_savedList.length} artículos');
          
          for (int i = 0; i < _savedList.length; i++) {
            final remaining = _savedList[i]['remaining_quantity'] ?? 0;
            final available = _savedList[i]['stock_quantity'] ?? 0;
            final initialQty = remaining < available ? remaining : available;
            _rowControllers[i] = TextEditingController(text: initialQty.toString());
            _descRowControllers[i] = TextEditingController();
            print('[CONSUMO] _loadArticlesFromPickingOrder: Artículo $i - remaining: $remaining, available: $available, initialQty: $initialQty');
          }
          
          print('[CONSUMO] _loadArticlesFromPickingOrder: setState completado, _savedList.length: ${_savedList.length}');
        });
        print('[CONSUMO] _loadArticlesFromPickingOrder: setState ejecutado exitosamente');
      } else {
        print('[CONSUMO] _loadArticlesFromPickingOrder: ERROR - Widget no montado, no se puede ejecutar setState');
      }
    } catch (e, stackTrace) {
      print('[CONSUMO] _loadArticlesFromPickingOrder: ERROR GENERAL - $e');
      print('[CONSUMO] _loadArticlesFromPickingOrder: StackTrace: $stackTrace');
      if (mounted) {
        _showSnackBarSafe('Error al cargar artículos de la orden: ${e.toString()}');
      }
    }
    print('[CONSUMO] _loadArticlesFromPickingOrder: FIN');
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    print('[CONSUMO DEBUG] _buildItems: Iniciando, opts.length: ${opts.length}');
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
    } catch (e, stackTrace) {
      print('[CONSUMO DEBUG] _buildItems: ERROR - $e');
      print('[CONSUMO DEBUG] _buildItems: StackTrace: $stackTrace');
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
    print('[CONSUMO DEBUG] _handleSubmitConsumo: Iniciando');
    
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
    
    print('[CONSUMO DEBUG] _handleSubmitConsumo: Validaciones pasadas');
    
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
      print('[CONSUMO DEBUG] _handleSubmitConsumo: Registrando ${_pickedItems.length} movimientos');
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
          print('[CONSUMO DEBUG] _handleSubmitConsumo: Movimiento ${item['article_id']} registrado exitosamente');
        } catch (e) {
          errorCount++;
          print('[CONSUMO DEBUG] _handleSubmitConsumo: ERROR al registrar movimiento ${item['article_id']}: $e');
          // Continuar con los demás movimientos
        }
      }
      
      if (errorCount > 0) {
        _showSnackBarSafe('Se registraron $successCount movimientos, $errorCount fallaron');
      }
      
      // 7.3: Actualizar orden de picking
      print('[CONSUMO DEBUG] _handleSubmitConsumo: Actualizando orden de picking');
      final details = _pickingOrderDetails!['details'] ?? [];
      final updatedDetails = details.map<Map<String, dynamic>>((detail) {
        // Buscar si este detalle fue recogido
        final pickedItem = _pickedItems.firstWhere(
          (item) => item['picking_detail_id'] == detail['id'],
          orElse: () => {},
        );
        
        if (pickedItem.isNotEmpty) {
          final newPickedQty = (detail['picked_quantity'] ?? 0) + (pickedItem['quantity'] ?? 0);
          final requestedQty = detail['requested_quantity'] ?? 0;
          final lineStatus = newPickedQty >= requestedQty ? 'Completado' : 'Pendiente';
          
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
        print('[CONSUMO DEBUG] _handleSubmitConsumo: Orden de picking actualizada');
      } catch (e) {
        print('[CONSUMO DEBUG] _handleSubmitConsumo: ERROR al actualizar orden de picking: $e');
        // Continuar con la actualización de orden de salida
      }
      
      // 7.4: Actualizar orden de salida
      if (outputOrderId != null) {
        print('[CONSUMO DEBUG] _handleSubmitConsumo: Actualizando orden de salida $outputOrderId');
        
        // Determinar nuevo estado
        final allCompleted = updatedDetails.every((d) => d['line_status'] == 'Completado');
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
          print('[CONSUMO DEBUG] _handleSubmitConsumo: Orden de salida actualizada');
        } catch (e) {
          print('[CONSUMO DEBUG] _handleSubmitConsumo: ERROR al actualizar orden de salida: $e');
        }
      }
      
      if (mounted) {
        _showSnackBarSafe('Consumo interno registrado exitosamente', isError: false);
        Navigator.of(context).pop();
      }
    } catch (e, stackTrace) {
      print('[CONSUMO DEBUG] _handleSubmitConsumo: ERROR general: $e');
      print('[CONSUMO DEBUG] _handleSubmitConsumo: StackTrace: $stackTrace');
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
    print('[CONSUMO DEBUG] build: Iniciando build, _movementType: $_movementType, _currentStep: $_currentStep');
    print('[CONSUMO DEBUG] build: _loadingOptions: $_loadingOptions, _apiOptions.length: ${_apiOptions.length}');
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        Stepper(
          key: ValueKey('stepper_$_movementType'), // Forzar reconstrucción completa cuando cambia el tipo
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
                if (_step1Warehouse == null) {
                  _showSnackBarSafe('Seleccione almacén origen');
                  return;
                }
                if (_locationInner == null) {
                  _showSnackBarSafe('Seleccione ubicación destino interna');
                  return;
                }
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
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Seleccione tipo de movimiento'),
                  RadioListTile<String>(
                    title: const Text('Traslado a otro almacén'),
                    value: 'traslado',
                    groupValue: _movementType,
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _movementType = v);
                    },
                  ),
                  RadioListTile<String>(
                    title: const Text('Traslado dentro del mismo almacén'),
                    value: 'traslado_interno',
                    groupValue: _movementType,
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _movementType = v);
                    },
                  ),
                  RadioListTile<String>(
                    title: const Text('Consumo'),
                    value: 'consumo',
                    groupValue: _movementType,
                    onChanged: (v) {
                      print('[CONSUMO DEBUG] RadioListTile onChanged: Valor recibido: $v');
                      if (v == null || v != 'consumo') {
                        print('[CONSUMO DEBUG] RadioListTile onChanged: Valor inválido, retornando');
                        return;
                      }
                      print('[CONSUMO DEBUG] RadioListTile onChanged: Valor válido, programando Future.microtask');
                      // Usar Future.microtask para evitar bloqueos durante el build
                      Future.microtask(() {
                        print('[CONSUMO DEBUG] RadioListTile onChanged: Future.microtask ejecutado');
                        if (!mounted) {
                          print('[CONSUMO DEBUG] RadioListTile onChanged: Widget no montado, retornando');
                          return;
                        }
                        print('[CONSUMO DEBUG] RadioListTile onChanged: Ejecutando setState');
                        try {
                          setState(() {
                            print('[CONSUMO DEBUG] RadioListTile onChanged: Dentro de setState');
                            _currentStep = 0;
                            _movementType = v;
                            // Resetear variables de consumo interno
                            _selectedPickingOrder = null;
                            _pickingOrderDetails = null;
                            _pickedItems.clear();
                            _savedList = [];
                            _outputOrderInfo = null;
                            _step1Warehouse = null;
                            _pickingOrders = [];
                            _loadingPickingOrders = false;
                            print('[CONSUMO DEBUG] RadioListTile onChanged: Variables reseteadas');
                          });
                          print('[CONSUMO DEBUG] RadioListTile onChanged: setState completado exitosamente');
                        } catch (e, stackTrace) {
                          print('[CONSUMO DEBUG] RadioListTile onChanged: ERROR en setState - $e');
                          print('[CONSUMO DEBUG] RadioListTile onChanged: StackTrace: $stackTrace');
                        }
                      });
                      print('[CONSUMO DEBUG] RadioListTile onChanged: Función onChanged finalizada');
                    },
                  ),
                  if (_movementType == 'traslado_interno') ...[
                    const SizedBox(height: 12),
                    _loadingOptions
                        ? const LinearProgressIndicator()
                        : SelectComponent(
                            label: 'Almacén origen *',
                            items: _buildItems(_apiOptions),
                            value: _step1Warehouse,
                            onChanged: (v) {
                              setState(() {
                                _locationInner = null;
                                _step1Warehouse = v;
                                _pickedItems.clear();
                                _selectedOption = null;
                                _savedList = [];
                                // if (_selectedOption == _step1Warehouse) {
                                //   _selectedOption = null;
                                //   _savedList = [];
                                //   _pickedItems.clear();
                                // }
                              });
                            },
                          ),
                    const SizedBox(height: 12),
                    _loadingOptions && _step1Warehouse == null
                        ? SizedBox.shrink()
                        : SelectComponent(
                            label: 'Ubicación destino interna',
                            items: _buildItemsInner(_apiOptions),
                            value: _locationInner,
                            onChanged: (v) {
                              setState(() {
                                _locationInner = v;
                                if (_selectedOption == _locationInner) {
                                  _selectedOption = null;
                                  _savedList = [];
                                  _pickedItems.clear();
                                }
                              });
                            },
                          ),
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
                      print('[CONSUMO DEBUG] build: ANTES del if consumo, _movementType: $_movementType');
                      return const SizedBox.shrink();
                    },
                  ),
                  if (_movementType == 'consumo') ...[
                    Builder(
                      builder: (context) {
                        print('[CONSUMO DEBUG] build: Construyendo selector de almacén para consumo');
                        print('[CONSUMO DEBUG] build: _loadingOptions: $_loadingOptions, _apiOptions.isEmpty: ${_apiOptions.isEmpty}');
                        print('[CONSUMO DEBUG] build: _apiOptions: $_apiOptions');
                        try {
                          if (_loadingOptions) {
                            print('[CONSUMO DEBUG] build: Mostrando LinearProgressIndicator');
                            return const SizedBox(height: 12, child: LinearProgressIndicator());
                          }
                          if (_apiOptions.isEmpty) {
                            print('[CONSUMO DEBUG] build: Mostrando "Cargando almacenes..."');
                            return const SizedBox(height: 12, child: Text('Cargando almacenes...'));
                          }
                          print('[CONSUMO DEBUG] build: Construyendo SelectComponent');
                          print('[CONSUMO DEBUG] build: Llamando _buildItems');
                          final items = _buildItems(_apiOptions);
                          print('[CONSUMO DEBUG] build: Items construidos: ${items.length}');
                          print('[CONSUMO DEBUG] build: Creando SelectComponent');
                          return Padding(
                            padding: const EdgeInsets.only(top: 12.0),
                            child: SelectComponent(
                              label: 'Almacén *',
                              items: items,
                              value: _step1Warehouse,
                              onChanged: (v) {
                                print('[CONSUMO DEBUG] SelectComponent onChanged: Almacén seleccionado: $v');
                                try {
                                  setState(() {
                                    print('[CONSUMO DEBUG] SelectComponent onChanged: Dentro de setState');
                                    _step1Warehouse = v;
                                    // Limpiar datos relacionados
                                    _selectedPickingOrder = null;
                                    _pickingOrderDetails = null;
                                    _pickedItems.clear();
                                    _savedList = [];
                                    _outputOrderInfo = null;
                                    _pickingOrders = [];
                                    _loadingPickingOrders = false;
                                    print('[CONSUMO DEBUG] SelectComponent onChanged: Variables actualizadas');
                                  });
                                  print('[CONSUMO DEBUG] SelectComponent onChanged: setState completado');
                                } catch (e, stackTrace) {
                                  print('[CONSUMO DEBUG] SelectComponent onChanged: ERROR - $e');
                                  print('[CONSUMO DEBUG] SelectComponent onChanged: StackTrace: $stackTrace');
                                }
                                // NO cargar automáticamente - se cargará cuando avance al siguiente paso
                              },
                            ),
                          );
                        } catch (e, stackTrace) {
                          print('[CONSUMO DEBUG] build: ERROR al construir selector - $e');
                          print('[CONSUMO DEBUG] build: StackTrace: $stackTrace');
                          return Text('Error: $e');
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
            // FASE 3.3: Step para seleccionar orden de picking (solo consumo)
            if (_movementType == 'consumo')
              Step(
                title: const Text('Seleccionar orden de picking'),
                isActive: _currentStep >= 1,
                state: _currentStep > 1
                    ? StepState.complete
                    : StepState.indexed,
                content: Column(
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
                                  child: Text('Destino: ${_outputOrderInfo!['destination']}'),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Builder(
                      builder: (context) {
                        print('[CONSUMO DEBUG] build: Construyendo selector de órdenes de picking');
                        print('[CONSUMO DEBUG] build: _loadingPickingOrders: $_loadingPickingOrders');
                        print('[CONSUMO DEBUG] build: _pickingOrders.length: ${_pickingOrders.length}');
                        
                        if (_loadingPickingOrders) {
                          return const LinearProgressIndicator();
                        }
                        
                        if (_pickingOrders.isEmpty) {
                          return const Text('No hay órdenes de picking disponibles');
                        }
                        
                        print('[CONSUMO DEBUG] build: Construyendo SelectComponent con ${_pickingOrders.length} órdenes');
                        return SelectComponent(
                          label: 'Orden de picking *',
                          items: _pickingOrders.map((order) {
                            final code = order['code'] ?? 'N/A';
                            final observations = order['observations'] ?? '';
                            final id = order['id'];
                            return DropdownMenuItem(
                              value: id,
                              child: Text('$code${observations.isNotEmpty ? ' - $observations' : ''}'),
                            );
                          }).toList(),
                          value: _selectedPickingOrder,
                          onChanged: (v) {
                            print('[CONSUMO DEBUG] SelectComponent orden picking: Orden seleccionada: $v');
                            if (!mounted || v == null) {
                              print('[CONSUMO DEBUG] SelectComponent orden picking: v es null o widget no montado');
                              return;
                            }
                            print('[CONSUMO DEBUG] SelectComponent orden picking: Ejecutando setState');
                            setState(() {
                              _selectedPickingOrder = v;
                              _pickingOrderDetails = null;
                              _pickedItems.clear();
                              _savedList = [];
                              _outputOrderInfo = null;
                            });
                            print('[CONSUMO DEBUG] SelectComponent orden picking: setState completado, llamando _loadPickingOrderDetails');
                            // Cargar detalles de la orden seleccionada
                            _loadPickingOrderDetails(v).then((_) {
                              print('[CONSUMO DEBUG] SelectComponent orden picking: _loadPickingOrderDetails completado');
                              if (mounted) {
                                print('[CONSUMO DEBUG] SelectComponent orden picking: _savedList.length después de cargar: ${_savedList.length}');
                              }
                            }).catchError((e) {
                              print('[CONSUMO DEBUG] SelectComponent orden picking: ERROR en _loadPickingOrderDetails: $e');
                            });
                          },
                        );
                      },
                    ),
                  ],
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
              content: Column(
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
                                        items:
                                            _buildItems(_apiOptions.where((o) {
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
                                          if (v != null &&
                                              _articleSearchQuery.isNotEmpty) {
                                            handleArticlesFetch(v,
                                                query: _articleSearchQuery);
                                          }
                                        },
                                        validator: (v) =>
                                            v == null ? 'Requerido' : null,
                                      ),
                                      const SizedBox(height: 12),
                                      if (_selectedOption != null)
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
                                        onChanged: _onArticleSearchChangedLocal,
                                      ),
                                    ],
                                  )
                                : SizedBox.shrink(),
                          ],
                        ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      print('[CONSUMO DEBUG] build: Step Picking artículos - _movementType: $_movementType, _savedList.length: ${_savedList.length}, _selectedPickingOrder: $_selectedPickingOrder');
                      if (_savedList.isEmpty) {
                        if (_movementType == 'consumo' && _selectedPickingOrder != null) {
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
                          if (_movementType == 'consumo' && _pickingOrderDetails != null) ...[
                            Card(
                              color: Colors.blue.shade50,
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                      Text('Orden de salida: ${_outputOrderInfo!['code'] ?? 'N/A'}'),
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
                          if (_movementType == 'consumo') const SizedBox(height: 12),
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
                            if (_movementType == 'consumo' && _articleSearchQuery.isNotEmpty) {
                              if (!name.toLowerCase().contains(_articleSearchQuery)) {
                                return const SizedBox.shrink();
                              }
                            }
                            
                            final saved =
                                int.tryParse('${item['stock_quantity']}') ?? 0;
                            final requestedQty = item['requested_quantity'] ?? 0;
                            final pickedQty = item['picked_quantity'] ?? 0;
                            final remainingQty = item['remaining_quantity'] ?? 0;
                            
                            final ctrl = _rowControllers[i] ??
                                TextEditingController(text: (remainingQty < saved ? remainingQty : saved).toString());
                            _rowControllers[i] = ctrl;
                            final descCtrl = _descRowControllers[i] ??
                                TextEditingController();
                            _descRowControllers[i] = descCtrl;
                            
                            // Calcular cantidad máxima permitida
                            final maxQty = remainingQty < saved ? remainingQty : saved;
                            
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Card(
                                color: remainingQty <= 0 ? Colors.grey.shade200 : null,
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(name,
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold)),
                                                const SizedBox(height: 8),
                                                if (_movementType == 'consumo') ...[
                                                  Text('Solicitado: $requestedQty'),
                                                  Text('Ya recogido: $pickedQty'),
                                                  Text('Pendiente: $remainingQty', 
                                                    style: TextStyle(
                                                      color: remainingQty > 0 ? Colors.orange : Colors.green,
                                                      fontWeight: FontWeight.bold,
                                                    )),
                                                  const SizedBox(height: 4),
                                                ],
                                                Text('Ubicación: ${item['location_inner']?['name'] ?? 'N/A'}'),
                                                const SizedBox(height: 4),
                                                Text('Disponible: $saved',
                                                  style: TextStyle(
                                                    color: saved < remainingQty ? Colors.red : Colors.black,
                                                  )),
                                              ],
                                            ),
                                          ),
                                          SizedBox(
                                            width: 100,
                                            child: TextField(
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
                                                  _showSnackBarSafe('La cantidad no puede exceder $maxQty (pendiente: $remainingQty, disponible: $saved)');
                                                }
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton(
                                            onPressed: remainingQty <= 0 ? null : () {
                                              final qty =
                                                  int.tryParse(ctrl.text) ?? 0;
                                              if (qty <= 0) {
                                                _showSnackBarSafe('Cantidad inválida');
                                                return;
                                              }
                                              if (qty > maxQty) {
                                                _showSnackBarSafe('La cantidad no puede exceder $maxQty');
                                                return;
                                              }
                                              final articleId = (article is Map)
                                                  ? article['id']
                                                  : null;
                                              final existingIndex =
                                                  _pickedItems.indexWhere((e) =>
                                                      e['article_id'] == articleId &&
                                                      e['picking_detail_id'] == item['picking_detail_id']);
                                              setState(() {
                                                if (existingIndex >= 0) {
                                                  _pickedItems[existingIndex]
                                                      ['quantity'] = qty;
                                                } else {
                                                  _pickedItems.add({
                                                    'article_id': articleId,
                                                    'name': name,
                                                    'quantity': qty,
                                                    'warehouse_id': _step1Warehouse,
                                                    'stock_quantity_from_q': item[
                                                        'stock_quantity_from_q'],
                                                    'location_inner_id':
                                                        item['location_inner_id'],
                                                    'origin_id': item['origin_id'],
                                                    'picking_detail_id': item['picking_detail_id'],
                                                    'requested_quantity': requestedQty,
                                                    'picked_quantity': pickedQty,
                                                    'remaining_quantity': remainingQty,
                                                  });
                                                }
                                                // Descontar de disponible local
                                                final newAvailable = saved - qty;
                                                item['stock_quantity'] =
                                                    newAvailable < 0
                                                        ? 0
                                                        : newAvailable;
                                                ctrl.text = item['stock_quantity']
                                                    .toString();
                                              });
                                              _showSnackBarSafe('Artículo agregado', isError: false);
                                            },
                                            child: const Text('Recoger'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).where((widget) {
                            // Filtrar SizedBox vacíos que se generan cuando el artículo no pasa el filtro de búsqueda
                            if (widget is SizedBox && widget.child == null) {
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
            Step(
              title: const Text('Resumen'),
              isActive: _currentStep >= (_movementType == 'consumo' ? 3 : 2),
              state: _currentStep > (_movementType == 'consumo' ? 3 : 2)
                  ? StepState.complete
                  : (_currentStep == (_movementType == 'consumo' ? 3 : 2) ? StepState.editing : StepState.indexed),
              content: _pickedItems.isEmpty
                  ? const Text('No hay artículos recogidos')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Información de orden de salida para consumo
                        if (_movementType == 'consumo' && _outputOrderInfo != null) ...[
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
                                      child: Text('Destino: ${_outputOrderInfo!['destination']}'),
                                    ),
                                  if (_pickingOrderDetails != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4.0),
                                      child: Text('Orden de picking: ${_pickingOrderDetails!['code'] ?? 'N/A'}'),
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
                                    ? (o['id'] ?? o['value'] ?? o['code'] ?? o)
                                    : o;
                                return id == _step1Warehouse;
                              }, orElse: () => {'name': _step1Warehouse})['name'] ?? _step1Warehouse}'),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('ID: ${e['article_id']} | Cantidad: ${e['quantity']}'),
                                    if (_movementType == 'consumo' && e['requested_quantity'] != null) ...[
                                      const SizedBox(height: 4),
                                      Text('Solicitado: ${e['requested_quantity']} | Ya recogido: ${e['picked_quantity'] ?? 0}'),
                                    ],
                                  ],
                                ),
                                trailing: TextButton(
                                  onPressed: () {
                                    setState(() {
                                      try {
                                        final int qty = (e['quantity'] as int?) ?? 0;
                                        final whId = e['warehouse_id'];
                                        
                                        // Buscar el artículo en _savedList para devolver el stock
                                        final idx = _savedList.indexWhere((it) {
                                          if (_movementType == 'consumo') {
                                            return it['picking_detail_id'] == e['picking_detail_id'];
                                          } else {
                                            final a = it['article'];
                                            final id = (a is Map) ? a['id'] : null;
                                            return id == e['article_id'];
                                          }
                                        });
                                        
                                        if (idx >= 0) {
                                          final current = int.tryParse(
                                                  '${_savedList[idx]['stock_quantity']}') ??
                                              0;
                                          final newVal = current + qty;
                                          _savedList[idx]['stock_quantity'] = newVal;
                                          final c = _rowControllers[idx];
                                          if (c != null) c.text = newVal.toString();
                                        }
                                        
                                        // Remover de _pickedItems
                                        if (_movementType == 'consumo') {
                                          _pickedItems.removeWhere((x) =>
                                              x['article_id'] == e['article_id'] &&
                                              x['picking_detail_id'] == e['picking_detail_id']);
                                        } else {
                                          _pickedItems.removeWhere((x) =>
                                              x['article_id'] == e['article_id'] &&
                                              x['warehouse_id'] == whId);
                                        }
                                      } catch (err) {
                                        print('[CONSUMO DEBUG] Error al quitar artículo: $err');
                                      }
                                    });
                                    _showSnackBarSafe('Artículo removido', isError: false);
                                  },
                                  child: const Text('Quitar'),
                                ),
                              ),
                            )),
                      ],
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
