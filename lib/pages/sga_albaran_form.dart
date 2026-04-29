import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaAlbaranForm extends StatefulWidget {
  final String idAlbaran;
  final List products;
  final int? idForm;
  final Map<String, dynamic>? details;
  const SgaAlbaranForm({
    super.key,
    required this.idAlbaran,
    required this.products,
    this.idForm,
    required this.details,
  });

  @override
  State<SgaAlbaranForm> createState() => _SgaAlbaranFormState();
}

class _SgaAlbaranFormState extends State<SgaAlbaranForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final List<File> _damagePhotos = [];
  List<String> _uploadedPhotoPaths = [];
  int _currentStep = 0;
  bool albaranCheck = false;
  bool? _packagingDamaged;
  bool priceCheck = false;
  final List<Map<String, dynamic>> _selectedProductos = [];
  final Map<String, int> _validatedCountsById = {};

  bool get _allAlbaranChecked =>
      _selectedProductos.isNotEmpty &&
      _selectedProductos.every((p) => p['albaranCheck'] == true);
  bool get _allPriceChecked =>
      _selectedProductos.isNotEmpty &&
      _selectedProductos.every((p) => p['priceCheck'] == true);

  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  dynamic _selectedWarehouse;
  List<dynamic> _receptionSlots = [];
  List<dynamic> _quarantineSlots = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Step navigation ──────────────────────────────────────────────────────

  void _onStepContinue() {
    if (_currentStep == 0 && _packagingDamaged == true) {
      if (_damagePhotos.isEmpty && _uploadedPhotoPaths.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Debe tomar una foto del daño antes de continuar')));
        return;
      }
    }
    if (_currentStep < 1) {
      setState(() => _currentStep += 1);
      return;
    }
    if (_currentStep == 1) {
      if (_selectedWarehouse == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Seleccione un almacén')),
        );
        return;
      }
    }
  }

  void _onStepCancel() {
    if (_currentStep > 0) setState(() => _currentStep -= 1);
  }

  bool _canContinue() {
    if (_currentStep == 0) return _packagingDamaged != null;
    return false;
  }

  // ── API ──────────────────────────────────────────────────────────────────

  Future<void> _fetchLocationSlots() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/location/slots/dependency/reception?warehouse_id=$_selectedWarehouse',
      );
      final reception = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      if (mounted) setState(() => _receptionSlots = reception);
    } catch (_) {}
  }

  Future<void> _fetchQuarantineSlots() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/sga/location/slots/dependency/quarantine?warehouse_id=$_selectedWarehouse',
        loader: false,
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      if (mounted) setState(() => _quarantineSlots = data);
    } catch (_) {}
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
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  // ── Submit handlers ──────────────────────────────────────────────────────

  handleSubmit() async {
    try {
      List<String> uploadedPaths = [];
      if (_damagePhotos.isNotEmpty) {
        final uploadData = FormData();
        await multipleFiles(
            images: _damagePhotos, formData: uploadData, label: 'files[]');
        final Response upRes = await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/sga/upload/locationsv2',
          jsonData: uploadData,
        );
        final List dataRes = jsonDecode(upRes.data)['data'];
        uploadedPaths = dataRes.map((e) => e.toString()).toList();
      }
      final formData = FormData.fromMap({
        'id': widget.idForm,
        'date': DateTime.now().toIso8601String(),
        'check_albaran': _allAlbaranChecked ? 1 : 0,
        'check_price': _allPriceChecked ? 1 : 0,
        'images_report': jsonEncode([..._uploadedPhotoPaths, ...uploadedPaths]),
        'products': jsonEncode(_selectedProductos),
        'id_albaran': widget.idAlbaran,
        'warehouse_current_id': _selectedWarehouse,
      });
      if (mounted) {
        widget.idForm == null
            ? await GetHttpClientCustom().postDio(
                context: context,
                urlPath: 'api/v1/sga/receptionsv2',
                jsonData: formData)
            : await GetHttpClientCustom().postDio(
                context: context,
                urlPath: 'api/v1/sga/receptionsv2/${widget.idForm}',
                jsonData: formData);
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Albaran guardado'));
      }
      if (mounted) Navigator.of(context).pop();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  Future handleSubmitForProduct(Map<String, dynamic> p,
      {bool returnValue = false}) async {
    if (_selectedWarehouse == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleccione un almacén')),
      );
      return;
    }
    try {
      List<String> uploadedPaths = [];
      if (_damagePhotos.isNotEmpty) {
        final uploadData = FormData();
        await multipleFiles(
            images: _damagePhotos, formData: uploadData, label: 'files[]');
        final Response upRes = await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/sga/upload/locationsv2',
          jsonData: uploadData,
        );
        final List dataRes = jsonDecode(upRes.data)['data'];
        uploadedPaths = dataRes.map((e) => e.toString()).toList();
      }
      final formData = FormData.fromMap({
        "action": "validated",
        "slot_id": p['slot_id'],
      });
      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/albaran/receptions/lines/${p['productoId']}/review',
        jsonData: formData,
      );
      if (mounted) {
        if ((p['albaranCheck'] ?? false) == true &&
            (p['priceCheck'] ?? false) == true) {
          setState(() => _selectedProductos.remove(p));
        }
        if (returnValue) {
          return res;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalSuccessful('Item guardado'),
          );
        }
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
  }

  handleSubmitReport(sel, slot, text) async {
    try {
      await reportToIncident(sel, slot, text);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incidencia reportada y item removido')),
        );
        setState(() => _selectedProductos.remove(sel));
      }
    } catch (_) {}
  }

  handleSender(sel, slot, text) async {
    try {
      List<String> uploadedPaths = [];
      if (_damagePhotos.isNotEmpty) {
        final uploadData = FormData();
        await multipleFiles(
            images: _damagePhotos, formData: uploadData, label: 'files[]');
        final Response upRes = await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/sga/upload/locationsv2',
          jsonData: uploadData,
        );
        final List dataRes = jsonDecode(upRes.data)['data'];
        uploadedPaths = dataRes.map((e) => e.toString()).toList();
      }
      final allImages = [..._uploadedPhotoPaths, ...uploadedPaths];

      await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/albaran/receptions/lines/${sel['productoId']}/review',
        jsonData: FormData.fromMap({
          'action': 'validated',
          'slot_id': slot,
          'images_report': jsonEncode(allImages),
        }),
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Item guardado'),
        );
        setState(() => _selectedProductos.remove(sel));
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
          'article_id': e['article_id'],
          'warehouse_id': _selectedWarehouse,
          'location_inner_id': warehouseId,
          'internal_location': warehouseId,
          'stock_quantity': e['quantityValidated'],
          'reception_id': widget.idForm,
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

  reportToIncident(e, slotId, textReport) async {
    try {
      List<String> uploadedPaths = [];
      if (_damagePhotos.isNotEmpty) {
        final uploadData = FormData();
        await multipleFiles(
            images: _damagePhotos, formData: uploadData, label: 'files[]');
        final Response upRes = await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/sga/upload/locationsv2',
          jsonData: uploadData,
        );
        final List dataRes = jsonDecode(upRes.data)['data'];
        uploadedPaths = dataRes.map((e) => e.toString()).toList();
      }
      final allImages = [..._uploadedPhotoPaths, ...uploadedPaths];

      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/albaran/receptions/lines/${e['productoId']}/review',
        jsonData: FormData.fromMap({
          "action": "reported",
          "slot_id": slotId,
          "observations": textReport ?? "Incidencia reportada sin descripción",
          "type_id": 2,
          "images_report": jsonEncode(allImages),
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

  reportNoIncident(e, textReport) async {
    try {
      final Response res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/incidents/create',
        jsonData: FormData.fromMap({
          'article_in_warehouse_id': e['id'],
          'status_id': 6,
          'type_id': 3,
          'printed_qr': 0,
          'isIncident': 0,
          'currentTotal': e['stock_quantity'],
          'reception_id': widget.idForm,
          'description': 'No incidencia automatica',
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

  // ── Dialogs ───────────────────────────────────────────────────────────────

  void _showSaveDialog(Map<String, dynamic> p) {
    final primary = Theme.of(context).colorScheme.primary;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        dynamic selectedSlot;
        return StatefulBuilder(
          builder: (ctx, setSheet) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
              left: 20,
              right: 20,
              top: 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child:
                          Icon(Icons.save_outlined, color: primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Text('Guardar en ubicación',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 16),
                // Producto
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    border: Border.all(color: Colors.grey.shade200),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    p['descripcion']?.toString() ?? '',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 14),
                SelectComponent(
                  label: 'Ubicación interna',
                  items: _buildSlotItems(_receptionSlots),
                  value: selectedSlot,
                  onChanged: (v) => setSheet(() => selectedSlot = v),
                  validator: (v) => v == null ? 'Requerido' : null,
                ),
                const SizedBox(height: 16),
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
                        onPressed: selectedSlot == null
                            ? null
                            : () => handleSender(p, selectedSlot, ''),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Confirmar'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showReportDialog(Map<String, dynamic> p) {
    dynamic selectedSlot;
    final obsController = TextEditingController();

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
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.flag_outlined,
                    color: Colors.red.shade600, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child:
                    Text('Reportar incidencia', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    border: Border.all(color: Colors.grey.shade200),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    p['descripcion']?.toString() ?? '',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 14),
                SelectComponent(
                  label: 'Ubicación de cuarentena',
                  items: _buildSlotItems(_quarantineSlots),
                  value: selectedSlot,
                  onChanged: (v) => setDialog(() => selectedSlot = v),
                  validator: (v) => v == null ? 'Requerido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: obsController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Observaciones',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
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
                    onPressed: selectedSlot == null
                        ? null
                        : () => handleSubmitReport(
                            p, selectedSlot, obsController.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Reportar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _fmt(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} €';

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

  List<DropdownMenuItem> _buildSlotItems(List opts) {
    return opts.map((o) {
      if (o is Map) {
        final val = o['id'] ?? o['code'] ?? o;
        final code = o['code']?.toString() ?? '';
        final denomination = o['denominacion']?.toString() ?? '';
        final label =
            [code, denomination].where((s) => s.isNotEmpty).join(' - ');
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();

    if (_selectedProductos.isEmpty && widget.products.isNotEmpty) {
      final mapped = widget.products.map<Map<String, dynamic>>((p) {
        final name = p['short_desc']?.toString() ?? p['name']?.toString() ?? '';
        final qty =
            double.tryParse('${p['quantity_validated'] ?? p['quantity'] ?? 0}')
                    ?.toInt() ??
                0;
        final price = double.tryParse(
                '${p['unit_price'] ?? p['price'] ?? p['precio_unitario'] ?? p['precio'] ?? 0}') ??
            0.0;
        final code = p['sku_code']?.toString() ??
            p['code_sku']?.toString() ??
            p['code']?.toString() ??
            '';
        return {
          'productoId': p['id'],
          'descripcion': name,
          'nameProduct': name,
          'codigoArticulo': code,
          'cantidad': qty,
          'quantityValidated': qty,
          'unidadMedida': p['unit_measure']?.toString() ?? 'unidad',
          'precioUnitario': price,
          'albaranCheck': false,
          'priceCheck': false,
          'article_id': p['article_id'] ?? p['id'],
        };
      }).toList();
      _selectedProductos.addAll(mapped);
      _validatedCountsById.clear();
      for (final p in _selectedProductos) {
        final String id = p['productoId'].toString();
        final int max = (p['cantidad'] is int)
            ? p['cantidad'] as int
            : int.tryParse('${p['cantidad']}') ?? 0;
        _validatedCountsById[id] = max > 0 ? max : 1;
      }
    }

    if (widget.idForm != null) {
      final dynamic rawPhotos = widget.details!['images_report'];
      final List<dynamic> prephotos = rawPhotos is List
          ? rawPhotos
          : rawPhotos is String
              ? jsonDecode(rawPhotos.isEmpty ? '[]' : rawPhotos)
              : [];
      final List<String> photoPaths =
          prephotos.map((e) => e.toString()).toList();
      setState(() {
        _packagingDamaged = photoPaths.isEmpty ? false : true;
        _uploadedPhotoPaths = photoPaths;
        albaranCheck = widget.details!['check_albaran'] == 1;
        priceCheck = widget.details!['check_price'] == 1;
        _selectedWarehouse = widget.details!['warehouse_current_id'] ??
            widget.details!['warehouse_id'];
        for (final p in _selectedProductos) {
          p['albaranCheck'] = albaranCheck;
          p['priceCheck'] = priceCheck;
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouseOptions();
      _fetchLocationSlots();
      _fetchQuarantineSlots();
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      goBack: true,
      codeTitle: 'Formulario de Albarán SGA',
      listWidgetBaseAppBar: [],
      widgetList: [
        if (_loadingOptions) const LinearProgressIndicator(),
        Stepper(
          physics: const NeverScrollableScrollPhysics(),
          currentStep: _currentStep,
          onStepContinue: _onStepContinue,
          onStepCancel: _onStepCancel,
          controlsBuilder: (ctx, details) {
            final canContinue = _canContinue();
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  if (canContinue)
                    ElevatedButton(
                      onPressed: details.onStepContinue,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Continuar'),
                    ),
                  if (_currentStep > 0) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: details.onStepCancel,
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Anterior'),
                    ),
                  ],
                ],
              ),
            );
          },
          steps: [
            _buildStep0(primary),
            _buildStep1(primary),
          ],
        ),
      ],
    );
  }

  // ── Step 0: Embalaje ──────────────────────────────────────────────────────

  Step _buildStep0(Color primary) {
    return Step(
      title: const Text('Estado del embalaje'),
      isActive: _currentStep >= 0,
      state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text(
            '¿Algún embalaje presenta golpes o deterioro?',
            style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade800),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _OptionCard(
                  label: 'Sí, hay daños',
                  icon: Icons.warning_amber_rounded,
                  selected: _packagingDamaged == true,
                  selectedColor: Colors.orange.shade600,
                  onTap: () => setState(() => _packagingDamaged = true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _OptionCard(
                  label: 'Sin daños',
                  icon: Icons.check_circle_outline,
                  selected: _packagingDamaged == false,
                  selectedColor: primary,
                  onTap: () => setState(() {
                    _packagingDamaged = false;
                    _damagePhotos.clear();
                  }),
                ),
              ),
            ],
          ),
          if (_packagingDamaged == true) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                border: Border.all(color: Colors.orange.shade200),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.camera_alt_outlined,
                          color: Colors.orange.shade700, size: 18),
                      const SizedBox(width: 8),
                      Text('Fotografías del daño',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.orange.shade800)),
                      const Spacer(),
                      Text(
                          '${_damagePhotos.length + _uploadedPhotoPaths.length} foto(s)',
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.orange.shade700)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final File? img = await imageCamera();
                        if (img != null) setState(() => _damagePhotos.add(img));
                      },
                      icon: const Icon(Icons.add_a_photo, size: 18),
                      label: const Text('Tomar foto'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.orange.shade700,
                        side: BorderSide(color: Colors.orange.shade300),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  if (_damagePhotos.isNotEmpty ||
                      _uploadedPhotoPaths.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ..._damagePhotos.map((f) => _PhotoThumb(
                              child: Image.file(f,
                                  width: 90, height: 90, fit: BoxFit.cover),
                              onRemove: () =>
                                  setState(() => _damagePhotos.remove(f)),
                            )),
                        ..._uploadedPhotoPaths.map((path) => _PhotoThumb(
                              child: Image.network(
                                  urlDoc(url: path, context: context),
                                  width: 90,
                                  height: 90,
                                  fit: BoxFit.cover),
                              onRemove: () => setState(
                                  () => _uploadedPhotoPaths.remove(path)),
                            )),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  // ── Step 1: Revisión ──────────────────────────────────────────────────────

  Step _buildStep1(Color primary) {
    return Step(
      title: const Text('Revisión de productos'),
      isActive: _currentStep >= 1,
      state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          SelectComponent(
            label: 'Almacén',
            items: _buildItems(_apiOptions),
            value: _selectedWarehouse,
            onChanged: null,
            validator: (v) => v == null ? 'Requerido' : null,
          ),
          const SizedBox(height: 16),
          // Total price banner (from original products list)
          Builder(builder: (ctx) {
            final total = widget.products.fold<double>(0, (sum, p) {
              final price = double.tryParse(
                      '${p['unit_price'] ?? p['price'] ?? p['precio_unitario'] ?? p['precio'] ?? 0}') ??
                  0.0;
              final qty = double.tryParse(
                      '${p['quantity_validated'] ?? p['quantity'] ?? 0}') ??
                  0;
              return sum + price * qty;
            });
            if (total <= 0) return const SizedBox.shrink();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade200),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 1)),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.receipt_outlined,
                      size: 18, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Text('Total albarán',
                      style: TextStyle(
                          fontSize: 12.5, color: Colors.grey.shade600)),
                  const Spacer(),
                  Text(
                    _fmt(total),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            );
          }),

          if (_selectedProductos.isNotEmpty) ...[
            // Search
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o código',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () => setState(() {
                          _searchQuery = '';
                          _searchController.clear();
                        }),
                      )
                    : null,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
            const SizedBox(height: 12),
          ],

          Builder(builder: (ctx) {
            final filtered = _selectedProductos.where((p) {
              if (_searchQuery.trim().isEmpty) return true;
              final q = _searchQuery.trim().toLowerCase();
              final name = (p['descripcion'] ?? '').toString().toLowerCase();
              final code = (p['codigoArticulo'] ?? '').toString().toLowerCase();
              return name.contains(q) || code.contains(q);
            }).toList();

            if (_selectedProductos.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('Todos los productos han sido procesados',
                      style: TextStyle(color: Colors.grey)),
                ),
              );
            }
            if (filtered.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text('Sin resultados',
                      style: TextStyle(color: Colors.grey)),
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                          '${_selectedProductos.length}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _searchQuery.isNotEmpty
                            ? '${filtered.length} de ${_selectedProductos.length} producto(s)'
                            : '${_selectedProductos.length} producto(s) pendiente(s)',
                        style: TextStyle(
                            color: primary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                ...filtered.map((p) => _buildProductCard(p, primary)),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> p, Color primary) {
    final allChecked = (p['albaranCheck'] ?? false) == true &&
        (p['priceCheck'] ?? false) == true;
    final desc = p['descripcion']?.toString() ?? '';
    final code = p['codigoArticulo']?.toString() ?? '';
    final qtyInt = (p['cantidad'] is int)
        ? p['cantidad'] as int
        : int.tryParse('${p['cantidad']}') ?? 0;
    final unitPrice = (p['precioUnitario'] as double?) ?? 0.0;
    final lineTotal = unitPrice * qtyInt;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: allChecked ? primary : Colors.grey.shade200,
          width: allChecked ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: allChecked
                  ? primary.withOpacity(0.07)
                  : Colors.black.withOpacity(0.04),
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
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(desc,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$qtyInt uds',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Price info
          Row(
            children: [
              _PriceChip(
                  label: 'Precio/ud',
                  value: _fmt(unitPrice),
                  dim: unitPrice == 0),
              const SizedBox(width: 12),
              _PriceChip(
                  label: 'Total línea',
                  value: _fmt(lineTotal),
                  dim: lineTotal == 0,
                  highlight: lineTotal > 0),
            ],
          ),
          const SizedBox(height: 10),
          // Checkboxes
          _CheckRow(
            label: 'Cantidad correcta',
            value: (p['albaranCheck'] ?? false) as bool,
            primary: primary,
            onChanged: (v) => setState(() => p['albaranCheck'] = v ?? false),
          ),
          const SizedBox(height: 4),
          _CheckRow(
            label: 'Precio correcto',
            value: (p['priceCheck'] ?? false) as bool,
            primary: primary,
            onChanged: (v) => setState(() => p['priceCheck'] = v ?? false),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showReportDialog(p),
                  icon: const Icon(Icons.flag_outlined, size: 16),
                  label: const Text('Incidencia'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade600,
                    side: BorderSide(color: Colors.red.shade200),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (allChecked && _selectedWarehouse != null)
                      ? () => _showSaveDialog(p)
                      : null,
                  icon: const Icon(Icons.save_outlined, size: 16),
                  label: const Text('Guardar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _OptionCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  const _OptionCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? selectedColor.withOpacity(0.07) : Colors.white,
          border: Border.all(
            color: selected ? selectedColor : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? [
                  BoxShadow(
                      color: selectedColor.withOpacity(0.10),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 18,
                color: selected ? selectedColor : Colors.grey.shade500),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? selectedColor : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  final String label;
  final bool value;
  final Color primary;
  final ValueChanged<bool?> onChanged;

  const _CheckRow({
    required this.label,
    required this.value,
    required this.primary,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: value ? primary : Colors.transparent,
                border: Border.all(
                    color: value ? primary : Colors.grey.shade400, width: 1.5),
                borderRadius: BorderRadius.circular(5),
              ),
              child: value
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: value ? Colors.grey.shade800 : Colors.grey.shade600,
                fontWeight: value ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceChip extends StatelessWidget {
  final String label;
  final String value;
  final bool dim;
  final bool highlight;

  const _PriceChip({
    required this.label,
    required this.value,
    this.dim = false,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
            fontSize: 11.5, color: dim ? Colors.grey.shade400 : Colors.black87),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
                fontWeight: FontWeight.w500, color: Colors.black54),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: highlight ? Colors.black87 : null,
            ),
          ),
        ],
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
