import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:qr_flutter/qr_flutter.dart';

class SgaReceptionForm extends StatefulWidget {
  final int? idForm;
  final bool justPrint;
  const SgaReceptionForm({
    super.key,
    this.idForm,
    required this.justPrint,
  });

  @override
  State<SgaReceptionForm> createState() => _SgaReceptionFormState();
}

List<String> assigment = ['Asignar a mi', 'Especialidad'];

class _SgaReceptionFormState extends State<SgaReceptionForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  File? _damagePhoto;
  int _currentStep = 0;
  bool _excesoAlbaran = false;
  bool? _packagingDamaged;
  bool _discrepanciaPrecio = false;

  int _validatedCount =
      0; // legacy aggregate, now computed from _validatedCountsById
  final TextEditingController _productController = TextEditingController();
  final TextEditingController _labelNameController = TextEditingController();
  final TextEditingController _providerController = TextEditingController();
  int _labelsToPrint = 0;
  static const int _maxNameChars = 20;
  final List<Map<String, dynamic>> _productosSim = [
    {
      'productoId': 'PROD-001',
      'descripcion': 'Ordenador portátil Modelo X',
      'cantidad': 5,
      'precioUnitario': 750.0,
      'unidadMedida': 'unidad',
      'subtotal': 3750.0,
    },
    {
      'productoId': 'PROD-002',
      'descripcion': 'Ratón inalámbrico',
      'cantidad': 10,
      'precioUnitario': 20.0,
      'unidadMedida': 'unidad',
      'subtotal': 200.0,
    }
  ];
  Map<String, dynamic>? _selectedProducto; // legacy single selection
  final List<Map<String, dynamic>> _selectedProductos = [];
  final Map<String, int> _validatedCountsById = {};
  void _onStepContinue() {
    if (_currentStep == 0 &&
        _packagingDamaged == true &&
        _damagePhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Debe tomar una foto del daño antes de continuar')));
      return;
    }
    if (_currentStep < 2) {
      setState(() => _currentStep += 1);
      return;
    }
    if (_currentStep == 2) {
      handleSubmit();
    }
  }

  handleRegister() async {
    try {
      final Map<String, dynamic> res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/receptionsv2/${widget.idForm}',
      );
      final response = res['data'];
      print(response);

      if (response is Map) {
        setState(() {
          _currentStep = 2;
          _packagingDamaged = response['packaging_damaged'] == 1;
          _excesoAlbaran = response['excess_delivery_note'] == 1;
          _discrepanciaPrecio = response['price_discrepancy'] == 1;
          _validatedCount = response['validated_count'] ?? 0;
          _labelsToPrint = response['labels_to_print'] ?? 0;
          final metaRaw = response['delivery_note']?['meta'];
          try {
            final decoded = jsonDecode(metaRaw ?? '{}');
            _selectedProductos.clear();
            if (decoded is List) {
              _selectedProductos
                  .addAll(List<Map<String, dynamic>>.from(decoded));
            } else if (decoded is Map) {
              _selectedProductos.add(Map<String, dynamic>.from(decoded));
            }
          } catch (_) {
            _selectedProductos.clear();
          }
          // Initialize per-product validated counts to the maximum by default
          _validatedCountsById.clear();
          for (final p in _selectedProductos) {
            final String id = p['productoId'].toString();
            final int max = (p['cantidad'] is int)
                ? p['cantidad'] as int
                : int.tryParse('${p['cantidad']}') ?? 0;
            _validatedCountsById[id] = max > 0 ? max : 1;
          }
          _labelNameController.text = response['label_name'] ?? '';
          _providerController.text = response['provider'] ?? '';
        });
      }
    } on DioException catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError(errorMessage(e)));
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
      if (_excesoAlbaran || _discrepanciaPrecio || _selectedProductos.isEmpty) {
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
//  (_currentStep == 1 && (_excesoAlbaran || _discrepanciaPrecio))
//                     ? null
//                     : _onStepContinue
  }

  String _formatLatinDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  String _truncateName(String value) {
    final v = value.trim();
    return v.length > _maxNameChars ? v.substring(0, _maxNameChars) : v;
  }

  String _buildQrJson({required String name, required String provider}) {
    final data = {
      'nombre': _truncateName(name),
      'proveedor': provider.trim(),
      'fecha': _formatLatinDate(DateTime.now()),
    };
    return jsonEncode(data);
  }

  handleSubmit() async {
    try {
      final filex =
          _damagePhoto == null ? null : await addOneFile(file: _damagePhoto!);
      final formData = FormData.fromMap({
        'id': widget.idForm,
        'date': DateTime.now().toIso8601String(),
        'packaging_damaged': _packagingDamaged == true ? 1 : 0,
        'excess_delivery_note': _excesoAlbaran ? 1 : 0,
        'price_discrepancy': _discrepanciaPrecio ? 1 : 0,
        'validated_count':
            _validatedCountsById.values.fold<int>(0, (a, b) => a + b),
        'meta': jsonEncode(_selectedProductos),
        'labels_to_print': _labelsToPrint,
        'saved': _validatedCountsById.values.fold<int>(0, (a, b) => a + b),
        'article_short_desc': _selectedProductos.isNotEmpty
            ? _selectedProductos.first['descripcion']
            : '',
        'provider': _providerController.text.trim(),
        'label_name': _truncateName(_labelNameController.text),
        'file': filex,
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
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
            widget.justPrint
                ? 'Etiquetas SGA guardadas'
                : 'Recepción guardada'));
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

  Widget _labelPreviewCard({required String name, required String provider}) {
    final displayName = _truncateName(name);
    final fecha = _formatLatinDate(DateTime.now());
    final qrJson = _buildQrJson(name: name, provider: provider);
    return Container(
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(6),
        color: Colors.white,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: QrImageView(
              data: qrJson,
              version: QrVersions.auto,
              size: 120,
            ),
          ),
          Column(
            children: [
              Text(
                displayName.isEmpty ? 'Nombre' : displayName,
                style: const TextStyle(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                'Proveedor: '
                '${provider.trim().isEmpty ? 'Proveedor' : provider.trim()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text('Fecha: $fecha'),
              const SizedBox(height: 8),
            ],
          )
        ],
      ),
    );
  }

  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.idForm != null) {
        handleRegister();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      keyForm: _formKey,
      widgetList: [
        widget.justPrint
            ? SingleChildScrollView(
                child: Column(children: [
                  const Divider(height: 24),
                  Padding(
                    padding: const EdgeInsets.only(top: 48.0),
                    child: const TextSingleComponent(
                      textContent: 'Etiquetas',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _labelNameController,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    maxLength: _maxNameChars,
                    onChanged: (_) => setState(() {}),
                  ),
                  TextFormField(
                    controller: _providerController,
                    decoration: const InputDecoration(labelText: 'Proveedor'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () {
                          setState(() {
                            if (_labelsToPrint > 0) _labelsToPrint--;
                          });
                        },
                        tooltip: 'Menos etiquetas',
                      ),
                      Text('Etiquetas: $_labelsToPrint',
                          style: Theme.of(context).textTheme.titleMedium),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () {
                          setState(() {
                            final int max =
                                _validatedCount > 0 ? _validatedCount : 999;
                            if (_labelsToPrint < max) _labelsToPrint++;
                          });
                        },
                        tooltip: 'Más etiquetas',
                      ),
                      const SizedBox(width: 12),
                      if (_validatedCount > 0) Text('Máx: $_validatedCount'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Previsualización'),
                  const SizedBox(height: 8),
                  if (_labelsToPrint == 0)
                    const Text('Sin etiquetas para previsualizar'),
                  if (_labelsToPrint > 0)
                    Wrap(children: [
                      _labelPreviewCard(
                        name: _labelNameController.text,
                        provider: _providerController.text,
                      ),
                    ]),
                  if (_labelsToPrint > 12) Text('+${_labelsToPrint - 12} más'),
                ]),
              )
            : Stepper(
                physics: NeverScrollableScrollPhysics(),
                currentStep: _currentStep,
                onStepContinue:
                    validateSteps() == true ? _onStepContinue : null,
                onStepCancel: _onStepCancel,
                steps: [
                    Step(
                      title: const Text('Paso 1'),
                      content: Column(
                        children: [
                          const Text(
                              '¿El embalaje tiene algún golpe o deterioro?'),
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
                                    if (v == false) _damagePhoto = null;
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
                                  if (_damagePhoto == null)
                                    TextButtonWithIcon(
                                      label: 'Tomar Foto',
                                      icon: Icons.camera_alt,
                                      onClick: () async {
                                        final File? imageFromCamera =
                                            await imageCamera();
                                        if (imageFromCamera != null) {
                                          setState(() =>
                                              _damagePhoto = imageFromCamera);
                                        }
                                      },
                                    ),
                                  if (_damagePhoto != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.check_circle,
                                              color: Colors.green),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Foto añadida: ' +
                                                  _damagePhoto!.path
                                                      .split('/')
                                                      .last,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.topRight,
                                            child: IconButton(
                                              onPressed: () {
                                                setState(
                                                    () => _damagePhoto = null);
                                              },
                                              icon: Icon(Icons.delete,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .primary),
                                              tooltip: 'Eliminar foto',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (_damagePhoto != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Image.file(
                                              _damagePhoto!,
                                              width: double.infinity,
                                              height: 180,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            )
                        ],
                      ),
                      isActive: _currentStep >= 0,
                      state: _currentStep > 0
                          ? StepState.complete
                          : StepState.indexed,
                    ),
                    Step(
                      title: const Text('Paso 2'),
                      content: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                              'Seleccione un producto del albarán (simulado):'),
                          const SizedBox(height: 8),
                          Autocomplete<Map<String, dynamic>>(
                            optionsBuilder:
                                (TextEditingValue textEditingValue) {
                              final q =
                                  textEditingValue.text.trim().toLowerCase();
                              if (q.isEmpty) return _productosSim;
                              return _productosSim.where((p) =>
                                  p['productoId']
                                      .toString()
                                      .toLowerCase()
                                      .contains(q) ||
                                  p['descripcion']
                                      .toString()
                                      .toLowerCase()
                                      .contains(q));
                            },
                            displayStringForOption: (opt) =>
                                '${opt['productoId']} - ${opt['descripcion']}',
                            fieldViewBuilder:
                                (context, controller, focusNode, onSubmit) {
                              _productController.value = controller.value;
                              return TextField(
                                controller: controller,
                                focusNode: focusNode,
                                decoration: const InputDecoration(
                                  labelText: 'Buscar producto',
                                  hintText: 'ID o descripción',
                                ),
                              );
                            },
                            onSelected: (opt) {
                              setState(() {
                                final String id = opt['productoId'].toString();
                                final already = _selectedProductos.any(
                                    (p) => p['productoId'].toString() == id);
                                if (!already) {
                                  _selectedProductos
                                      .add(Map<String, dynamic>.from(opt));
                                  final int max = (opt['cantidad'] is int)
                                      ? opt['cantidad'] as int
                                      : int.tryParse('${opt['cantidad']}') ?? 0;
                                  _validatedCountsById[id] =
                                      _validatedCountsById[id] ??
                                          (max > 0 ? max : 1);
                                }
                                setState(() {
                                  _productController.clear();
                                });
                              });
                            },
                            optionsViewBuilder: (context, onSelected, options) {
                              return Align(
                                alignment: Alignment.topLeft,
                                child: Material(
                                  elevation: 4,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                        maxHeight: 240, maxWidth: 600),
                                    child: ListView.builder(
                                      padding: EdgeInsets.zero,
                                      itemCount: options.length,
                                      itemBuilder: (context, index) {
                                        final opt = options.elementAt(index);
                                        return ListTile(
                                          dense: true,
                                          title: Text(
                                              '${opt['productoId']} - ${opt['descripcion']}'),
                                          subtitle: Text(
                                              'Cant: ${opt['cantidad']} | USD ${opt['precioUnitario']}'),
                                          onTap: () => onSelected(opt),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          if (_selectedProductos.isNotEmpty)
                            Column(
                              children: _selectedProductos.map((p) {
                                return Card(
                                  margin: const EdgeInsets.only(top: 4),
                                  child: ListTile(
                                    title: Text(
                                        '${p['productoId']} - ${p['descripcion']}'),
                                    subtitle: Text(
                                        'Cant: ${p['cantidad']} ${p['unidadMedida']}  |  USD ${p['precioUnitario']}'),
                                    trailing: IconButton(
                                      tooltip: 'Quitar',
                                      icon: const Icon(Icons.close),
                                      onPressed: () {
                                        setState(() {
                                          final String id =
                                              p['productoId'].toString();
                                          _selectedProductos.removeWhere((e) =>
                                              e['productoId'].toString() == id);
                                          _validatedCountsById.remove(id);
                                        });
                                      },
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          if (_selectedProductos.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('¿Hay exceso de albarán?'),
                              value: _excesoAlbaran,
                              onChanged: (v) =>
                                  setState(() => _excesoAlbaran = v ?? false),
                            ),
                            const SizedBox(height: 12),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                  '¿Hay alguna discrepancia con respecto al precio mayor a medio euro?'),
                              value: _discrepanciaPrecio,
                              onChanged: (v) => setState(
                                  () => _discrepanciaPrecio = v ?? false),
                            ),
                            if (_excesoAlbaran || _discrepanciaPrecio)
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
                      state: _currentStep > 1
                          ? StepState.complete
                          : StepState.indexed,
                    ),
                    Step(
                      title: const Text('Paso 3'),
                      content: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                                'Indique la cantidad de artículos validados'),
                            const SizedBox(height: 8),
                            if (_selectedProductos.isEmpty)
                              const Text('No hay productos seleccionados'),
                            if (_selectedProductos.isNotEmpty)
                              Column(
                                children: _selectedProductos.map((p) {
                                  final String id = p['productoId'].toString();
                                  final int max = (p['cantidad'] is int)
                                      ? p['cantidad'] as int
                                      : int.tryParse('${p['cantidad']}') ?? 0;
                                  final int current =
                                      _validatedCountsById[id] ?? max;
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                        '${p['productoId']} - ${p['descripcion']}'),
                                    subtitle: Text('Máx: $max'),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                              Icons.remove_circle_outline),
                                          onPressed: () {
                                            setState(() {
                                              final int cur =
                                                  _validatedCountsById[id] ?? 1;
                                              if (cur > 1)
                                                _validatedCountsById[id] =
                                                    cur - 1;
                                            });
                                          },
                                          tooltip: 'Disminuir',
                                        ),
                                        SizedBox(
                                          width: 64,
                                          child: TextFormField(
                                            initialValue: '$current',
                                            keyboardType: TextInputType.number,
                                            textAlign: TextAlign.center,
                                            onChanged: (v) {
                                              final int? val = int.tryParse(v);
                                              setState(() {
                                                final int clamped =
                                                    (val == null || val < 1)
                                                        ? 1
                                                        : (val > max
                                                            ? max
                                                            : val);
                                                _validatedCountsById[id] =
                                                    clamped;
                                              });
                                            },
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                              Icons.add_circle_outline),
                                          onPressed: () {
                                            setState(() {
                                              final int cur =
                                                  _validatedCountsById[id] ?? 0;
                                              if (cur < max)
                                                _validatedCountsById[id] =
                                                    cur + 1;
                                            });
                                          },
                                          tooltip: 'Aumentar',
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                      isActive: _currentStep >= 2,
                      state: _currentStep == 2
                          ? StepState.editing
                          : StepState.indexed,
                    ),
                  ])
      ],
      goBack: true,
      codeTitle: widget.justPrint ? 'Etiquetas SGA' : 'Recepción SGA',
      listWidgetBaseAppBar: [
        IconButton(
          icon: Icon(
            Icons.save,
            color: Theme.of(context).colorScheme.onSecondary,
          ),
          tooltip: 'Sincronizar datos',
          onPressed: _currentStep >= 1 && validateSteps() ? handleSubmit : null,
        ),
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
