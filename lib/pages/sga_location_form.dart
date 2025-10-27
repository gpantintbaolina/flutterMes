import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaLocationForm extends StatefulWidget {
  final int idForm;
  final int amountArticles;
  final int idArticle;
  const SgaLocationForm({
    super.key,
    required this.amountArticles,
    required this.idForm,
    required this.idArticle,
  });

  @override
  State<SgaLocationForm> createState() => _SgaLocationFormState();
}

class _SgaLocationFormState extends State<SgaLocationForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Selector desde API
  bool _loadingOptions = false;
  List<dynamic> _apiOptions = [];
  dynamic _selectedOption;

  // Ubicaciones internas por almacen
  List<dynamic> _internalOptions = [];
  dynamic _selectedInternalOption;

  // Campos de formulario
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _descController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        _qtyController.text = widget.amountArticles.toString();
      });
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

  String? _qtyValidator(String? v) {
    if (v == null || v.trim().isEmpty) return 'Requerido';
    final n = int.tryParse(v.trim());
    if (n == null) return 'Número inválido';
    if (n < 1) return 'La cantidad mínima es 1';
    final max = widget.amountArticles;
    if (n > max) return 'La cantidad máxima es $max';
    return null;
  }

  bool get _canSubmit {
    return _selectedOption != null &&
        _selectedInternalOption != null &&
        _qtyValidator(_qtyController.text) == null;
  }

  handleSubmit() async {
    // Lógica para enviar el formulario
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/sga/locationsv2', // ajustar si aplica
        jsonData: FormData.fromMap({
          'reception_id': widget.idForm,
          'warehouse_id': _selectedOption,
          'quantity': int.parse(_qtyController.text.trim()),
          'article_location': _descController.text.trim(),
          'internal_location': _selectedInternalOption,
        }),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Formulario enviado correctamente'),
        );
        Navigator.of(context).pop(); // Volver a la pantalla anterior
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError(errorMessage(e)),
        );
      }
    }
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
                    label: 'Seleccionar opción',
                    items: _buildItems(_apiOptions),
                    value: _selectedOption,
                    onChanged: (v) {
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
                      });
                    },
                    validator: (v) => v == null ? 'Requerido' : null,
                  ),
                  const SizedBox(height: 12),
                  SelectComponent(
                    label: 'Ubicación interna',
                    items: _buildItems(_internalOptions),
                    value: _selectedInternalOption,
                    onChanged: (v) =>
                        setState(() => _selectedInternalOption = v),
                    validator: (v) => v == null ? 'Requerido' : null,
                  ),
                ],
              ),
        const SizedBox(height: 12),
        // Campo numérico cantidad
        TextFieldComponent(
          label:
              'Cantidad de artículos: (${widget.amountArticles} disponibles)',
          controller: _qtyController,
          keyboardType: TextInputType.number,
          formattings: [FilteringTextInputFormatter.digitsOnly],
          validator: _qtyValidator,
          onChanged: (_) => setState(() {}),
        ),
        if (_qtyValidator(_qtyController.text) != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _qtyValidator(_qtyController.text)!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        const SizedBox(height: 12),
        // Campo descripción
        TextFieldComponent(
          label: 'Descripción donde se ubica',
          controller: _descController,
          maxLines: 3,
        ),
      ],
      goBack: true,
      codeTitle: 'Ubicaciones SGA',
      listWidgetBaseAppBar: [
        IconButton(
          onPressed: _canSubmit
              ? () {
                  if (_formKey.currentState?.validate() != true) return;
                  handleSubmit();
                }
              : null,
          icon: Icon(Icons.save,
              color: Theme.of(context).colorScheme.onSecondary),
          tooltip: 'Guardar',
        )
      ],
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
