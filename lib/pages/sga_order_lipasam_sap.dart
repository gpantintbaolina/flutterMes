/// Página de recepción de pedidos SAP para el módulo SGA de Lipasam.
///
/// Implementa un asistente de 3 pasos:
///
/// - **Paso 0 – Datos del pedido**: el usuario elige almacén, rango de fechas
///   y número de pedido/proveedor para consultar SAP.
/// - **Paso 1 – Líneas del pedido**: muestra las posiciones devueltas por SAP
///   y permite validar la cantidad recibida por línea mediante un diálogo.
/// - **Paso 2 – Confirmar recepción**: resume los artículos seleccionados,
///   permite añadir fechas de documento / contabilización y referencia del
///   proveedor, y solicita al backend que genere el albarán en SAP y registre
///   la recepción de forma transaccional.
///
/// ### Flujo de datos
/// ```
/// SapLipasamService.login()
///   → SapLipasamService.consultarPedidos()             (paso 0→1)
///   → GetHttpClientCustom.postJsonDio(                  (paso 2, submit)
///        albaran/receptions/generate)  ── el backend orquesta
///        login SAP + generar_albaran + persistencia (ver SPEC-069)
/// ```
///
/// La app ya NO llama a SAP para mutar: el paso 2 envía una intención de
/// recepción con una `idempotency_key` (ver [handleSubmitSap]) y el backend
/// genera el albarán en SAP dentro de una transacción idempotente. Los errores
/// de SAP llegan normalizados en `errors.description` (rotulados `SAP: …`).
///
/// Si alguna cantidad supera la cantidad pendiente del pedido, el ítem queda
/// marcado como exceso. Antes de enviar debe reportarse la incidencia a través
/// de [handleSubmit] (valida artículo → crea stock → crea incidencia).
///
/// La lógica pura (comparaciones, formateo, parsing de respuestas SAP) vive en
/// [SgaOrderLipasamLogic] para poder testearse de forma unitaria.
library;

import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/sga_slots_picker_sheet.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';
import 'package:flutter_application_1/services/sap_lipasam.dart';
import 'package:flutter_application_1/hooks/format_date.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/hooks/uuid.dart';
import 'package:flutter_application_1/pages/sga_order_lipasam_logic.dart';

/// Pantalla principal del flujo de recepción de pedidos SAP (Lipasam).
class SgaOrderLipasamSap extends StatefulWidget {
  const SgaOrderLipasamSap({super.key});

  @override
  State<SgaOrderLipasamSap> createState() => _SgaOrderLipasamSapState();
}

class _SgaOrderLipasamSapState extends State<SgaOrderLipasamSap> {
  List<dynamic> _apiOptions = [];
  dynamic _selectedWarehouse;
  bool _loadingOptions = false;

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
  // Activo por defecto: oculta las líneas con MENGE_PDTE = 0 (ya recibidas).
  bool _hideNoPending = true;
  // Paso 2: con proveedores grandes SAP devuelve cientos de líneas. Se muestran
  // 10 y un buscador por SKU / nombre; el resto con "Ver todas".
  static const int _lineLimit = 10;
  final TextEditingController _lineSearchController = TextEditingController();
  String _lineSearch = '';
  bool _showAllLines = false;

  @override
  void dispose() {
    _lineSearchController.dispose();
    super.dispose();
  }

  bool _loadingSap = false;
  bool _loadingSubmit = false;
  List<Map<String, dynamic>> _itemsSeleccionados = [];
  dynamic _selectedSlotId;
  final List<File> _albaranPhotos = [];

  bool _exceedsPending(Map<String, dynamic> sel) =>
      SgaOrderLipasamLogic.exceedsPending(sel);

  bool _hasUnreportedExcesses() =>
      SgaOrderLipasamLogic.hasUnreportedExcesses(_itemsSeleccionados);

  final Set<String> _cantidadOkKeys = {};
  final Set<String> _precioOkKeys = {};

  String _itemKey(Map<String, dynamic> item) =>
      SgaOrderLipasamLogic.lineKey(item);

  bool _canValidate(Map<String, dynamic> item) {
    final key = _itemKey(item);
    return _cantidadOkKeys.contains(key) && _precioOkKeys.contains(key);
  }

  void _showRecibirDialog(Map<String, dynamic> item) {
    final existing = _itemsSeleccionados.firstWhere(
      (s) => s['key'] == _itemKey(item),
      orElse: () => {},
    );
    int currentQty = existing.isNotEmpty
        ? num.tryParse((existing['quantity'] ?? '0').toString())?.toInt() ?? 0
        : 0;
    final ctrl = TextEditingController(text: currentQty.toString());
    final formKey = GlobalKey<FormState>();
    final primary = Theme.of(context).colorScheme.primary;
    final code = item['MATNR']?.toString() ?? '';
    final desc = item['TXZ01']?.toString() ?? '';
    final maxQty =
        num.tryParse((item['MENGE_PDTE'] ?? '0').toString())?.toInt() ?? 0;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child:
                    Icon(Icons.inventory_2_outlined, color: primary, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Validar cantidad', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (code.isNotEmpty || desc.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      border: Border.all(color: Colors.grey.shade200),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (code.isNotEmpty)
                          Text(code,
                              style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w600)),
                        if (desc.isNotEmpty)
                          Text(desc,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Text('Cantidad recibida',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    GestureDetector(
                      onTap: currentQty > 0
                          ? () => setDialog(() {
                                currentQty--;
                                ctrl.text = currentQty.toString();
                              })
                          : null,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: currentQty > 0
                              ? primary.withOpacity(0.08)
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: currentQty > 0
                                  ? primary.withOpacity(0.3)
                                  : Colors.grey.shade200),
                        ),
                        child: Icon(Icons.remove,
                            size: 20,
                            color: currentQty > 0
                                ? primary
                                : Colors.grey.shade300),
                      ),
                    ),
                    Expanded(
                      child: TextFormField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                          isDense: true,
                        ),
                        onChanged: (v) {
                          final n = int.tryParse(v);
                          if (n != null) setDialog(() => currentQty = n);
                        },
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 0) return 'Número inválido';
                          if (n == 0) {
                            return 'La cantidad debe ser mayor a 0';
                          }
                          return null;
                        },
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setDialog(() {
                        currentQty++;
                        ctrl.text = currentQty.toString();
                      }),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: primary.withOpacity(0.3)),
                        ),
                        child: Icon(Icons.add, size: 20, color: primary),
                      ),
                    ),
                  ],
                ),
                if (maxQty > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Pendiente: $maxQty unidades',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade500)),
                  ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (formKey.currentState?.validate() != true) {
                        return;
                      }
                      final qty = ctrl.text.trim();
                      // Un albarán en SAP es de un solo pedido.
                      final other = SgaOrderLipasamLogic.otherSelectedOrder(
                          _itemsSeleccionados, item);
                      if (other != null) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          snackBarFinalError(
                              'Ya hay líneas validadas del pedido $other. Un '
                              'albarán solo puede incluir líneas de un mismo pedido.'),
                        );
                        return;
                      }
                      setState(() {
                        final entry = {
                          'key': _itemKey(item),
                          'n_pedido': item['EBELN']?.toString() ?? '',
                          'codeSku': item['MATNR'],
                          'quantity': qty,
                          'short_desc': item['TXZ01'],
                          'unit_measure': item['MEINS'],
                          'n_position_order': item['BNFPO'],
                          'cantidad_pendiente': item['MENGE_PDTE'],
                          'preis': item['PREIS'],
                          'kntp': item['KNTTP'],
                          'kostl': item['KOSTL']?.toString().trim() ?? '',
                          'equnr': item['EQUNR']?.toString().trim() ?? '',
                          'eqktx': item['EQKTX']?.toString().trim() ?? '',
                          'aufnr': item['AUFNR']?.toString().trim() ?? '',
                        };
                        final idx = _itemsSeleccionados.indexWhere(
                          (s) => s['key'] == _itemKey(item),
                        );
                        if (idx >= 0) {
                          _itemsSeleccionados[idx] = entry;
                        } else {
                          _itemsSeleccionados.add(entry);
                        }
                      });
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        snackBarFinalSuccessful('Item agregado'),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Validar cantidad'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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

  Future<dynamic> _pickTemporarySlot() async {
    final picked = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaSlotsPickerSheet(
        warehouseId: _selectedWarehouse,
        fetchingSlots:
            'api/v1/sga/location/slots/dependency/reception?warehouse_id=$_selectedWarehouse',
      ),
    );
    return picked?['id'];
  }

  Future<void> _fetchWarehouseOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      setState(() {
        _apiOptions = data;
        _selectedWarehouse = sgaDefaultWarehouseId(data, _selectedWarehouse);
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  /// Clave de idempotencia del intento de recepción en curso. Se genera una
  /// sola vez por intento y se reutiliza en los reintentos tras un fallo de red
  /// para que el backend no genere un segundo albarán en SAP. Se limpia (a
  /// null) tras un éxito, de modo que la siguiente recepción use una clave
  /// nueva.
  String? _idempotencyKey;

  /// Genera el albarán en SAP + registra la recepción en el backend a través
  /// del endpoint transaccional e idempotente
  /// `api/v1/sga/albaran/receptions/generate` (ver SPEC-069).
  ///
  /// La app ya NO habla directo con SAP: envía la intención de recepción
  /// (posiciones, fechas, referencia, fotos y una `idempotency_key`) y el
  /// backend orquesta login + `generar_albaran` + persistencia en una sola
  /// transacción. Los errores de SAP llegan normalizados en
  /// `errors.description` (rotulados `SAP: …`) y se muestran con
  /// [errorMessageLipasam].
  Future<void> handleSubmitSap() async {
    setState(() => _loadingSubmit = true);
    // Reutilizar la misma clave en reintentos; solo se renueva tras éxito.
    _idempotencyKey ??= uuidV4();
    try {
      final uploadedPaths = await _uploadAlbaranPhotos();
      final positions =
          SgaOrderLipasamLogic.buildSapPositions(_itemsSeleccionados);
      final fechaDocumento = formatDateYmd(
          DateTime.tryParse(_fechaDocumentoController.text) ?? DateTime.now());
      final fechaContabilizacion = formatDateYmd(
          DateTime.tryParse(_fechaContabilizacionController.text) ??
              DateTime.now());

      final payload = {
        'idempotency_key': _idempotencyKey,
        'n_pedido': SgaOrderLipasamLogic.albaranOrder(
            _itemsSeleccionados, _orderNumberController.text),
        'fecha_documento': fechaDocumento,
        'fecha_contabilizacion': fechaContabilizacion,
        'referencia_proveedor': _referenciaProveedorController.text,
        'n_proveedor': _providerNumberController.text,
        'warehouse_current_id': _selectedWarehouse,
        'slot_id': _selectedSlotId,
        'positions': positions,
        'images_report': uploadedPaths,
      };

      await GetHttpClientCustom().postJsonDio(
        context: context,
        urlPath: 'api/v1/sga/albaran/receptions/generate',
        jsonData: payload,
      );

      // Éxito (o respuesta idempotente 200): la clave queda consumida.
      _idempotencyKey = null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Albarán generado y recepción registrada'),
        );
        Navigator.of(context).pop();
      }
    } on DioException catch (e) {
      // Se conserva _idempotencyKey para que un reintento no duplique el
      // albarán en SAP.
      if (mounted) {
        final status = e.response?.statusCode;
        // 502/504: SAP inalcanzable/timeout. El interceptor global reemplaza
        // el cuerpo de los 5xx por un mensaje genérico, así que fijamos aquí
        // el mensaje del contrato (SPEC-069). El resto (400/422 con
        // errors.description "SAP: …", o sin conexión) lo resuelve
        // errorMessageLipasam.
        final msg = (status == 502 || status == 504)
            ? 'SAP no disponible, reintente en unos minutos'
            : errorMessageLipasam(e);
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(msg),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingSubmit = false);
    }
  }

  Future<List<String>> _uploadAlbaranPhotos() async {
    if (_albaranPhotos.isEmpty) return [];
    final uploadData = FormData();
    await multipleFiles(
        images: _albaranPhotos, formData: uploadData, label: 'files[]');
    final Response upRes = await GetHttpClientCustom().postDio(
      context: context,
      urlPath: 'api/v1/sga/upload/locationsv2',
      jsonData: uploadData,
    );
    final List dataRes = jsonDecode(upRes.data)['data'];
    return dataRes.map((e) => e.toString()).toList();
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
    } catch (_) {}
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

  String _formatDate(DateTime d) => SgaOrderLipasamLogic.formatDate(d);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // Sin filtro de fechas en pantalla: se listan todos los pedidos y el operario no
    // tiene que elegir rango. SAP exige desde/hasta en consultar_pedidos, así que se
    // manda el rango más amplio posible (y filterByLfdat no descarta nada).
    _desdeController.text = '1900-01-01';
    _hastaController.text = '2099-01-01';
    _fechaDocumentoController.text = _formatDate(now);
    _fechaContabilizacionController.text = _formatDate(now);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouseOptions();
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ScaffoldGetAssetsComponent(
      codeTitle: 'Verificación de Pedidos',
      keyForm: _formKey,
      goBack: true,
      widgetList: [
        if (_loadingSap || _loadingSubmit || _loadingOptions)
          const LinearProgressIndicator(),
        Stepper(
          currentStep: _currentStep,
          physics: const NeverScrollableScrollPhysics(),
          controlsBuilder: (ctx, details) {
            final isLast = _currentStep == 2;
            final blocking = isLast &&
                _itemsSeleccionados.any((sel) =>
                    _exceedsPending(sel) && sel['reported_excess'] != true);
            final noItems = isLast && _itemsSeleccionados.isEmpty;
            final missingDates = isLast &&
                (_fechaDocumentoController.text.trim().isEmpty ||
                    _fechaContabilizacionController.text.trim().isEmpty);
            final disabled = _loadingSap ||
                _loadingSubmit ||
                blocking ||
                noItems ||
                missingDates;

            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  ElevatedButton(
                    onPressed: disabled ? null : details.onStepContinue,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: (_loadingSap || _loadingSubmit) && isLast
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isLast ? 'Generar albarán' : 'Continuar'),
                  ),
                  if (_currentStep > 0) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: (_loadingSap || _loadingSubmit)
                          ? null
                          : details.onStepCancel,
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Atrás'),
                    ),
                  ],
                ],
              ),
            );
          },
          onStepContinue: () async {
            if (_currentStep == 0) {
              if (_formKey.currentState!.validate()) {
                setState(() => _loadingSap = true);
                try {
                  final loginRes = await SapLipasamService().login(context);
                  _sapToken = loginRes['token'];
                  final consultar = await SapLipasamService().consultarPedidos(
                    context: context,
                    token: _sapToken!,
                    desde: _desdeController.text,
                    hasta: _hastaController.text,
                    numeroPedido: _orderNumberController.text,
                    numeroProveedor: _providerNumberController.text,
                  );
                  // El proxy del backend normaliza `posiciones` a lista plana
                  // (ya sin el envoltorio `.item` de SAP).
                  final raw = consultar['posiciones'];
                  final pedidosMap = SgaOrderLipasamLogic.filterByLfdat(
                    SgaOrderLipasamLogic.parsePedidosRaw(raw),
                    _desdeController.text,
                    _hastaController.text,
                  );
                  setState(() {
                    _itemsSeleccionados = [];
                    _pedidosMap = pedidosMap;
                    _lineSearchController.clear();
                    _lineSearch = '';
                    _showAllLines = false;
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
              if (_fechaContabilizacionController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Fecha de contabilización es requerida')),
                );
                return;
              }
              final slotId = await _pickTemporarySlot();
              if (slotId == null) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'Debe seleccionar la ubicación temporal de los artículos')),
                  );
                }
                return;
              }
              _selectedSlotId = slotId;
              await handleSubmitSap();
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) setState(() => _currentStep--);
          },
          steps: [
            _buildStep0(primary),
            _buildStep1(primary),
            _buildStep2(primary),
          ],
        ),
      ],
    );
  }

  // ── Step 0: Datos ──────────────────────────────────────────────────────────

  Step _buildStep0(Color primary) {
    return Step(
      title: const Text('Datos del pedido'),
      isActive: _currentStep >= 0,
      state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_loadingOptions) const LinearProgressIndicator(),
          const SizedBox(height: 4),
          SelectComponent(
            label: 'Almacén',
            items: _buildItems(_apiOptions),
            value: _selectedWarehouse,
            onChanged: _apiOptions.isEmpty
                ? null
                : (v) => setState(() => _selectedWarehouse = v),
            validator: (v) => v == null ? 'Requerido' : null,
          ),
          if (!_loadingOptions && _apiOptions.isEmpty)
            const SgaNoWarehouseNotice(),
          const SizedBox(height: 12),
          TextFormField(
            controller: _orderNumberController,
            decoration: InputDecoration(
              labelText: 'Número de pedido',
              prefixIcon: const Icon(Icons.tag, size: 20),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            validator: (v) {
              final order = _orderNumberController.text.trim();
              final prov = _providerNumberController.text.trim();
              if (order.isEmpty && prov.isEmpty) {
                return 'Ingrese número de pedido';
              }
              return null;
            },
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  // ── Step 1: Pedidos ────────────────────────────────────────────────────────

  Step _buildStep1(Color primary) {
    return Step(
      title: const Text('Líneas del pedido'),
      isActive: _currentStep >= 1,
      state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      content: _pedidosMap.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('Sin resultados',
                    style: TextStyle(color: Colors.grey)),
              ),
            )
          : Column(
              children: [
                _buildHideNoPendingSwitch(primary),
                _buildLineSearch(),
                if (_visibleLines.isNotEmpty && _searchedLines.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'Ninguna línea coincide con «$_lineSearch»',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                if (_visibleLines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'Todas las líneas del pedido están recibidas',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                ..._displayedLines.map((item) {
                  final menge = item['MENGE']?.toString() ?? '';
                  final preis = item['PREIS']?.toString() ?? '';
                  final txz01 = item['TXZ01']?.toString() ?? '';
                  final waers = item['WAERS']?.toString() ?? '';
                  final matnr = item['MATNR']?.toString() ?? '';
                  final peinh = item['PEINH']?.toString() ?? '';
                  final mengePdte = item['MENGE_PDTE']?.toString() ?? '';
                  final importe = item['IMPORTE']?.toString() ?? '';

                  final existing = _itemsSeleccionados.firstWhere(
                    (s) => s['key'] == _itemKey(item),
                    orElse: () => {},
                  );
                  final ebeln = item['EBELN']?.toString() ?? '';
                  final bnfpo = (item['BNFPO']?.toString() ?? '')
                      .replaceFirst(RegExp(r'^0+(?=.)'), '');
                  final isAdded = existing.isNotEmpty;
                  final addedQty = existing['quantity']?.toString() ?? '';
                  // Nada pendiente de recibir: la línea va en rojo (igual que en la web).
                  final noPending =
                      SgaOrderLipasamLogic.hasNoPending(mengePdte);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: noPending ? Colors.red.shade50 : Colors.white,
                      border: Border.all(
                        color: noPending
                            ? Colors.red.shade600
                            : isAdded
                                ? primary
                                : Colors.grey.shade200,
                        width: isAdded || noPending ? 1.5 : 1,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                            color: isAdded
                                ? primary.withOpacity(0.08)
                                : Colors.black.withOpacity(0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2)),
                      ],
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (ebeln.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('Pedido $ebeln · Pos. $bnfpo',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade600)),
                          ),
                        if (matnr.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(matnr,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey,
                                  letterSpacing: 0.5,
                                )),
                          ),
                        if (isAdded)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: primary.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle,
                                      size: 12, color: primary),
                                  const SizedBox(width: 4),
                                  Text('Validado: $addedQty',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: primary,
                                          fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        if (txz01.isNotEmpty)
                          Text(txz01,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 16,
                          runSpacing: 4,
                          children: [
                            if (menge.isNotEmpty)
                              _InfoChip(label: 'Cantidad', value: menge),
                            if (mengePdte.isNotEmpty)
                              _InfoChip(
                                  label: 'Pendiente',
                                  value: mengePdte,
                                  valueColor:
                                      noPending ? Colors.red.shade700 : null),
                            if (preis.isNotEmpty)
                              _InfoChip(
                                  label: 'Precio',
                                  value:
                                      '$preis${waers.isNotEmpty ? ' $waers' : ''}'),
                            if (importe.isNotEmpty)
                              _InfoChip(label: 'Importe', value: importe),
                            if (peinh.isNotEmpty)
                              _InfoChip(label: 'Base precio', value: peinh),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Builder(builder: (_) {
                          // KOSTL = centro de coste; KNTTP = tipo de imputación.
                          final kostl = item['KOSTL']?.toString().trim() ?? '';
                          final kntp = item['KNTTP']?.toString().trim() ?? '';
                          return Text(
                              [
                                kostl.isEmpty
                                    ? 'Sin centro de coste'
                                    : 'Centro de coste: $kostl',
                                if (kntp.isNotEmpty) 'Imputación: $kntp',
                              ].join(' · '),
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontStyle: kostl.isEmpty
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                  fontWeight: kostl.isEmpty
                                      ? FontWeight.normal
                                      : FontWeight.w600,
                                  color: kostl.isEmpty
                                      ? Colors.grey.shade500
                                      : primary));
                        }),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _ValidationChip(
                                label: 'Cantidad correcta',
                                icon: Icons.scale_outlined,
                                checked:
                                    _cantidadOkKeys.contains(_itemKey(item)),
                                color: primary,
                                onChanged: (v) => setState(() {
                                  final key = _itemKey(item);
                                  if (v) {
                                    _cantidadOkKeys.add(key);
                                  } else {
                                    _cantidadOkKeys.remove(key);
                                  }
                                }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ValidationChip(
                                label: 'Precio correcto',
                                icon: Icons.sell_outlined,
                                checked: _precioOkKeys.contains(_itemKey(item)),
                                color: primary,
                                onChanged: (v) => setState(() {
                                  final key = _itemKey(item);
                                  if (v) {
                                    _precioOkKeys.add(key);
                                  } else {
                                    _precioOkKeys.remove(key);
                                  }
                                }),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton.icon(
                            onPressed: _canValidate(item)
                                ? () => _showRecibirDialog(item)
                                : null,
                            icon: Icon(
                                isAdded
                                    ? Icons.edit_outlined
                                    : Icons.add_circle_outline,
                                size: 16),
                            label: Text(isAdded
                                ? 'Editar cantidad'
                                : 'Validar cantidad'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  isAdded ? Colors.grey.shade600 : primary,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey.shade300,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                if (_searchedLines.length > _lineLimit)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: Column(
                      children: [
                        Text(
                          'Mostrando ${_displayedLines.length} de '
                          '${_searchedLines.length} líneas',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _showAllLines = !_showAllLines),
                          icon: Icon(_showAllLines
                              ? Icons.expand_less
                              : Icons.expand_more),
                          label: Text(_showAllLines
                              ? 'Mostrar solo $_lineLimit'
                              : 'Ver todas (${_searchedLines.length})'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  List<Map<String, dynamic>> get _searchedLines =>
      SgaOrderLipasamLogic.searchLines(_visibleLines, _lineSearch);

  List<Map<String, dynamic>> get _displayedLines =>
      _showAllLines ? _searchedLines : _searchedLines.take(_lineLimit).toList();

  Widget _buildLineSearch() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: _lineSearchController,
        decoration: InputDecoration(
          isDense: true,
          labelText: 'Buscar por SKU o nombre',
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: _lineSearch.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => setState(() {
                    _lineSearchController.clear();
                    _lineSearch = '';
                  }),
                ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onChanged: (v) => setState(() => _lineSearch = v),
      ),
    );
  }

  List<Map<String, dynamic>> get _visibleLines =>
      SgaOrderLipasamLogic.visibleLines(_pedidosMap, _hideNoPending);

  Widget _buildHideNoPendingSwitch(Color primary) {
    final hidden = _pedidosMap.length - _visibleLines.length;
    final String desc;
    if (!_hideNoPending) {
      desc = 'Se muestran también las líneas con pendiente 0';
    } else if (hidden == 0) {
      desc = 'No hay líneas con pendiente 0';
    } else {
      desc = '$hidden línea${hidden == 1 ? '' : 's'} con pendiente 0 '
          'oculta${hidden == 1 ? '' : 's'}';
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _hideNoPending ? primary.withValues(alpha: 0.06) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _hideNoPending ? primary : Colors.grey.shade300,
        ),
      ),
      child: SwitchListTile(
        dense: true,
        value: _hideNoPending,
        activeColor: primary,
        secondary: const Icon(Icons.filter_alt_off_outlined, size: 20),
        title: const Text(
          'Ocultar líneas sin pendiente',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(desc, style: const TextStyle(fontSize: 11.5)),
        onChanged: (v) => setState(() => _hideNoPending = v),
      ),
    );
  }

  // ── Step 2: Seleccionados ──────────────────────────────────────────────────

  Step _buildStep2(Color primary) {
    return Step(
      title: const Text('Confirmar recepción'),
      isActive: _currentStep >= 2,
      state: StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          // Badge conteo
          if (_itemsSeleccionados.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.07),
                border: Border.all(color: primary.withOpacity(0.28)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: primary,
                    child: Text(
                      '${_itemsSeleccionados.length}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_itemsSeleccionados.length} artículo(s) seleccionado(s)',
                    style: TextStyle(
                        color: primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),

          // Fechas y referencia
          TextFormField(
            controller: _fechaDocumentoController,
            readOnly: true,
            decoration: InputDecoration(
              labelText: 'Fecha de documento',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              suffixIcon: const Icon(Icons.calendar_today, size: 18),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            onTap: () => _pickDate(_fechaDocumentoController),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _fechaContabilizacionController,
            readOnly: true,
            decoration: InputDecoration(
              labelText: 'Fecha de contabilización *',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              suffixIcon: const Icon(Icons.calendar_today, size: 18),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
            onTap: () => _pickDate(_fechaContabilizacionController),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _referenciaProveedorController,
            decoration: InputDecoration(
              labelText: 'Referencia del proveedor',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border.all(color: Colors.grey.shade200),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.camera_alt_outlined,
                        color: Colors.grey.shade700, size: 18),
                    const SizedBox(width: 8),
                    Text('Fotografías del albarán',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade800)),
                    const Spacer(),
                    Text('${_albaranPhotos.length} foto(s)',
                        style: TextStyle(
                            fontSize: 11.5, color: Colors.grey.shade600)),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final File? img = await imageCamera();
                      if (img != null) {
                        setState(() => _albaranPhotos.add(img));
                      }
                    },
                    icon: const Icon(Icons.add_a_photo, size: 18),
                    label: const Text('Tomar foto'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      side: BorderSide(color: primary.withOpacity(0.4)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                if (_albaranPhotos.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _albaranPhotos
                        .map((f) => _PhotoThumb(
                              child: Image.file(f,
                                  width: 90, height: 90, fit: BoxFit.cover),
                              onRemove: () =>
                                  setState(() => _albaranPhotos.remove(f)),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_itemsSeleccionados.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text('Sin items seleccionados',
                    style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            ..._itemsSeleccionados.map((sel) {
              final code = sel['codeSku']?.toString() ?? '';
              final qty = sel['quantity']?.toString() ?? '';
              final desc = sel['short_desc']?.toString() ?? '';
              final pending = sel['cantidad_pendiente']?.toString() ?? '';
              final qtyNum = num.tryParse(qty) ?? 0;
              final pendingNum = num.tryParse(pending) ?? 0;
              final exceeds = qtyNum > pendingNum;
              final reported = sel['reported_excess'] == true;
              final kntp = sel['kntp']?.toString().trim() ?? '';
              final kostl = sel['kostl']?.toString().trim() ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(
                    color: exceeds && !reported
                        ? Colors.red.shade200
                        : Colors.grey.shade200,
                    width: exceeds && !reported ? 1.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2)),
                  ],
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (code.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(code,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey,
                              letterSpacing: 0.5,
                            )),
                      ),
                    Text(desc,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        _InfoChip(label: 'Recibida', value: qty),
                        _InfoChip(label: 'Pendiente', value: pending),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // KOSTL = centro de coste (va a la etiqueta); KNTTP = imputación.
                    Text(
                        [
                          kostl.isEmpty
                              ? 'Sin centro de coste'
                              : 'Centro de coste: $kostl',
                          if (kntp.isNotEmpty) 'Imputación: $kntp',
                        ].join(' · '),
                        style: TextStyle(
                            fontSize: 11.5,
                            fontStyle: kostl.isEmpty
                                ? FontStyle.italic
                                : FontStyle.normal,
                            fontWeight: kostl.isEmpty
                                ? FontWeight.normal
                                : FontWeight.w600,
                            color: kostl.isEmpty
                                ? Colors.grey.shade500
                                : primary)),
                    if (exceeds && !reported)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'La cantidad supera la pendiente del pedido',
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.red.shade700),
                        ),
                      ),
                    if (exceeds && reported)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline,
                                color: Colors.orange.shade600, size: 14),
                            const SizedBox(width: 6),
                            Text('Exceso reportado',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.orange.shade700)),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => _itemsSeleccionados.remove(sel)),
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('Eliminar'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade600,
                          side: BorderSide(color: Colors.red.shade200),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoChip({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 11.5, color: Colors.black87),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
                fontWeight: FontWeight.w500, color: Colors.black54),
          ),
          TextSpan(
            text: value,
            style: TextStyle(fontWeight: FontWeight.w600, color: valueColor),
          ),
        ],
      ),
    );
  }
}

class _ValidationChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool checked;
  final Color color;
  final ValueChanged<bool> onChanged;

  const _ValidationChip({
    required this.label,
    required this.icon,
    required this.checked,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(!checked),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: checked ? color.withOpacity(0.10) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: checked ? color : Colors.grey.shade300,
            width: checked ? 1.3 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: checked
                  ? Icon(Icons.check_circle,
                      key: const ValueKey('on'), size: 17, color: color)
                  : Icon(icon,
                      key: const ValueKey('off'),
                      size: 17,
                      color: Colors.grey.shade500),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: checked ? FontWeight.w700 : FontWeight.w500,
                  color: checked ? color : Colors.grey.shade600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  final Widget child;
  final VoidCallback onRemove;

  const _PhotoThumb({required this.child, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(width: 90, height: 90, child: child),
        ),
        Positioned(
          right: 2,
          top: 2,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(3),
              child: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
