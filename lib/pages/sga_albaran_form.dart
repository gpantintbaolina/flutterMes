import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/download_file.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';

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
  final TextEditingController _labelNameController = TextEditingController();
  final TextEditingController _providerController = TextEditingController();
  int _labelsToPrint = 0;
  final List<Map<String, dynamic>> _selectedProductos = [];
  final Map<String, int> _validatedCountsById = {};

  // Selector de almacén (igual que SgaLocationForm)
  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  dynamic _selectedWarehouse;
  void _onStepContinue() {
    print(_uploadedPhotoPaths.length);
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
      handleSubmit();
    }
  }

  void _onStepCancel() {
    if (_currentStep > 0) {
      setState(() => _currentStep -= 1);
    }
  }

  bool validateSteps() {
    if (_currentStep == 0) {
      if (_packagingDamaged == null) {
        return false;
      }
    }
    if (_currentStep == 1) {
      if (!albaranCheck ||
          !priceCheck ||
          _selectedProductos.isEmpty ||
          _selectedWarehouse == null) {
        return false;
      }
    }
    if (_currentStep == 2) {
      // Ningún contador por producto puede ser 0
      final bool anyZero = _selectedProductos.any((p) {
        final String id = p['productoId'].toString();
        final int cur = _validatedCountsById[id] ?? 0;
        return cur < 1;
      });
      if (anyZero) return false;
      if (_labelsToPrint > 0) {
        if (_labelNameController.text.trim().isEmpty ||
            _providerController.text.trim().isEmpty) {
          return false;
        }
      }
    }
    return true;
//  (_currentStep == 1 && (albaranCheck || priceCheck))
//                     ? null
//                     : _onStepContinue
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
      // Silenciar, se mostrará select vacío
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

  onPress() {
    if (_currentStep >= 1 && _selectedWarehouse != null) {
      if (albaranCheck == true || priceCheck == true) {
        handleSubmit();
      }
    }
  }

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
        'check_albaran': albaranCheck ? 1 : 0,
        'check_price': priceCheck ? 1 : 0,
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
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Albaran guardado'));
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  @override
  void initState() {
    super.initState();

    // Map incoming widget.products to our internal product structure
    if (_selectedProductos.isEmpty && widget.products.isNotEmpty) {
      final mapped = widget.products.map<Map<String, dynamic>>((p) {
        final name = p['name']?.toString() ?? '';
        final qty = (p['quantity'] is int)
            ? p['quantity'] as int
            : int.tryParse('${p['quantity']}') ?? 0;
        return {
          'productoId': name,
          'descripcion': name,
          'nameProduct': name,
          'cantidad': qty,
          'quantityValidated': qty,
          'unidadMedida': 'unidad',
          'precioUnitario': 0.0,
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
      // Load existing data for editing
      final List<dynamic> prephotos =
          jsonDecode(widget.details!['images_report'] ?? '[]');
      final List<String> photoPaths =
          prephotos.map((e) => e.toString()).toList();
      setState(() {
        _currentStep = 1;
        _packagingDamaged = photoPaths.isEmpty ? false : true;
        _uploadedPhotoPaths = photoPaths;
        albaranCheck = widget.details!['check_albaran'] == 1;
        priceCheck = widget.details!['check_price'] == 1;
        _selectedWarehouse = widget.details!['warehouse_current_id'];
      });
      // This is a placeholder; actual implementation would fetch data from API
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWarehouseOptions();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        Stepper(
            physics: NeverScrollableScrollPhysics(),
            currentStep: _currentStep,
            onStepContinue: validateSteps() == true ? _onStepContinue : null,
            onStepCancel: _onStepCancel,
            steps: [
              Step(
                title: const Text('Paso 1'),
                content: Column(
                  children: [
                    const Text(
                        '¿Algun embalaje tiene algún golpe o deterioro?'),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<bool>(
                            title: const Text('Sí'),
                            value: true,
                            groupValue: _packagingDamaged,
                            onChanged: (v) =>
                                setState(() => _packagingDamaged = v),
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<bool>(
                            title: const Text('No'),
                            value: false,
                            groupValue: _packagingDamaged,
                            onChanged: (v) => setState(() {
                              _packagingDamaged = v;
                              if (v == false) _damagePhotos.clear();
                            }),
                          ),
                        ),
                      ],
                    ),
                    if (_packagingDamaged == true)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextButtonWithIcon(
                              label: 'Tomar Foto',
                              icon: Icons.camera_alt,
                              onClick: () async {
                                final File? imageFromCamera =
                                    await imageCamera();
                                if (imageFromCamera != null) {
                                  setState(
                                      () => _damagePhotos.add(imageFromCamera));
                                }
                              },
                            ),
                            if (_packagingDamaged == true)
                              Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        '${_damagePhotos.length + _uploadedPhotoPaths.length} foto(s) añadida(s)'),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: _damagePhotos.map((f) {
                                        return Stack(
                                          children: [
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Image.file(
                                                f,
                                                width: 120,
                                                height: 120,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                            Positioned(
                                              right: 0,
                                              top: 0,
                                              child: IconButton(
                                                icon: const Icon(Icons.close,
                                                    color: Colors.red),
                                                onPressed: () {
                                                  setState(() {
                                                    _damagePhotos.remove(f);
                                                  });
                                                },
                                                tooltip: 'Eliminar',
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: _uploadedPhotoPaths.map((path) {
                                        return Stack(
                                          children: [
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Image.network(
                                                urlDoc(
                                                    url: path,
                                                    context: context),
                                                width: 120,
                                                height: 120,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                            Positioned(
                                              right: 0,
                                              top: 0,
                                              child: IconButton(
                                                icon: const Icon(Icons.close,
                                                    color: Colors.red),
                                                onPressed: () {
                                                  setState(() {
                                                    _uploadedPhotoPaths
                                                        .remove(path);
                                                  });
                                                },
                                                tooltip: 'Eliminar',
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                    )
                                  ],
                                ),
                              ),
                          ],
                        ),
                      )
                  ],
                ),
                isActive: _currentStep >= 0,
                state:
                    _currentStep > 0 ? StepState.complete : StepState.indexed,
              ),
              Step(
                title: const Text('Paso 2'),
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_loadingOptions)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: LinearProgressIndicator(),
                      ),
                    SelectComponent(
                      label: 'Almacén',
                      items: _buildItems(_apiOptions),
                      value: _selectedWarehouse,
                      onChanged: (v) => setState(() => _selectedWarehouse = v),
                      validator: (v) => v == null ? 'Requerido' : null,
                    ),
                    const SizedBox(height: 12),
                    const Text('Productos del albarán:'),
                    const Text('Precio total del albarán: 439.50 €'),
                    const SizedBox(height: 8),
                    Column(
                      children: _selectedProductos.map((p) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: ItemMesDataTable(
                            setState: setState,
                            element: p,
                            listCard: _selectedProductos,
                            rowRaw: [
                              Flex(
                                direction: Axis.vertical,
                                children: [
                                  Text(
                                    'Producto',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onPrimary),
                                  ),
                                  Text('${p['descripcion']}',
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onPrimary,
                                      )),
                                ],
                              ),
                              Flex(
                                direction: Axis.vertical,
                                children: [
                                  Text(
                                    'Cantidad',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onPrimary),
                                  ),
                                  Text('${p['cantidad']}',
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onPrimary,
                                      ))
                                ],
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                    if (_selectedProductos.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                            'Marque con el check si la cantidad de albarán, es correcta'),
                        value: albaranCheck,
                        onChanged: (v) =>
                            setState(() => albaranCheck = v ?? false),
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                            'Marque con el check si la diferencia de precio del albarán es igual o mayor solo por medio euro'),
                        value: priceCheck,
                        onChanged: (v) =>
                            setState(() => priceCheck = v ?? false),
                      ),
                      if (!albaranCheck || !priceCheck)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Incidencia reportada al sistema')),
                              );
                            },
                            icon: const Icon(Icons.report),
                            label: const Text(
                                'Reportar al sistema de incidencias'),
                          ),
                        ),
                    ],
                  ],
                ),
                isActive: _currentStep >= 1,
                state:
                    _currentStep > 1 ? StepState.complete : StepState.indexed,
              ),
              // Step(
              //   title: const Text('Paso 3'),
              //   content: SingleChildScrollView(
              //     child: Column(
              //       crossAxisAlignment: CrossAxisAlignment.start,
              //       children: [
              //         const Text('Indique la cantidad de artículos validados'),
              //         const SizedBox(height: 8),
              //         if (_selectedProductos.isEmpty)
              //           const Text('No hay productos seleccionados'),
              //         if (_selectedProductos.isNotEmpty)
              //           Column(
              //             children: _selectedProductos.map((p) {
              //               final String id = p['productoId'].toString();
              //               final int max = (p['cantidad'] is int)
              //                   ? p['cantidad'] as int
              //                   : int.tryParse('${p['cantidad']}') ?? 0;
              //               final int current = _validatedCountsById[id] ?? max;
              //               return ListTile(
              //                 dense: true,
              //                 contentPadding: EdgeInsets.zero,
              //                 title: Text('${p['descripcion']}'),
              //                 subtitle: Text('Máx: $max'),
              //                 trailing: Row(
              //                   mainAxisSize: MainAxisSize.min,
              //                   children: [
              //                     IconButton(
              //                       icon:
              //                           const Icon(Icons.remove_circle_outline),
              //                       onPressed: () {
              //                         setState(() {
              //                           final int cur =
              //                               _validatedCountsById[id] ?? 1;
              //                           if (cur > 1)
              //                             _validatedCountsById[id] = cur - 1;
              //                         });
              //                       },
              //                       tooltip: 'Disminuir',
              //                     ),
              //                     SizedBox(
              //                       width: 64,
              //                       child: TextFormField(
              //                         initialValue: '$current',
              //                         keyboardType: TextInputType.number,
              //                         textAlign: TextAlign.center,
              //                         onChanged: (v) {
              //                           final int? val = int.tryParse(v);
              //                           setState(() {
              //                             final int clamped =
              //                                 (val == null || val < 1)
              //                                     ? 1
              //                                     : (val > max ? max : val);
              //                             _validatedCountsById[id] = clamped;
              //                           });
              //                         },
              //                       ),
              //                     ),
              //                     IconButton(
              //                       icon: const Icon(Icons.add_circle_outline),
              //                       onPressed: () {
              //                         setState(() {
              //                           final int cur =
              //                               _validatedCountsById[id] ?? 0;
              //                           if (cur < max)
              //                             _validatedCountsById[id] = cur + 1;
              //                         });
              //                       },
              //                       tooltip: 'Aumentar',
              //                     ),
              //                   ],
              //                 ),
              //               );
              //             }).toList(),
              //           ),
              //       ],
              //     ),
              //   ),
              //   isActive: _currentStep >= 2,
              //   state:
              //       _currentStep == 2 ? StepState.editing : StepState.indexed,
              // ),
            ])
      ],
      goBack: true,
      codeTitle: 'Formulario de Albarán SGA',
      listWidgetBaseAppBar: [
        IconButton(
          icon: Icon(
            Icons.save,
            color: Theme.of(context).colorScheme.onSecondary,
          ),
          tooltip: 'Sincronizar datos',
          onPressed: onPress,
        ),
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
