import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/qr_scanner_component.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_frontend/incidets_sga.dart';
import 'package:flutter_application_1/services/httpClient.dart';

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

  bool _loadingOptions = false;
  // Selector desde API
  List<dynamic> _apiOptions = [];
  dynamic _selectedOption;

  // Incidentes escaneados por QR
  List<IncidetsSga> incidentsSgaList = [];
  final Map<int, TextEditingController> _rowControllers = {};

  // Campos de formulario
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _dateTimeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchOptions();
    });
  }

  @override
  void dispose() {
    _plateController.dispose();
    _dateTimeController.dispose();
    for (final c in _rowControllers.values) {
      c.dispose();
    }
    _rowControllers.clear();
    super.dispose();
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

  bool get _canSubmit {
    return _selectedOption != null && incidentsSgaList.isNotEmpty;
  }

  handleSubmit() async {
    // Lógica para enviar el formulario

    final FormData form = FormData.fromMap({
      'id_warehouse_to': _selectedOption,
      'vehicle_plate': _plateController.text.trim(),
      'datetime': _dateTimeController.text.trim(),
      'articles': incidentsSgaList.map((item) {
        final reception = item.extraData['reception'];
        final article = reception is Map ? reception['article'] : null;
        final ctrl = _rowControllers[item.id];
        final quantity = int.tryParse(ctrl?.text ?? '') ?? 0;
        return {
          'id': article is Map ? article['id'] : null,
          'saved': item.currentTotal,
          'quantity': quantity,
          'reception_id': reception is Map ? reception['id'] : null,
        };
      }).toList(),
      'status_id': 1,
      'group_uuid': DateTime.now().millisecondsSinceEpoch.toString(),
    });
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/transfers/create/crossdocking', // ajustar si aplica
        jsonData: form,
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
        QrScannerComponent(
          debugIncidentId: 10,
          onIncidentsScanned: (incidents) {
            setState(() {
              incidentsSgaList = incidents;
            });
          },
        ),
        const SizedBox(height: 12),
        if (incidentsSgaList.isNotEmpty) ...[
          const Text('Artículos escaneados'),
          const SizedBox(height: 8),
          Column(
            children: List.generate(incidentsSgaList.length, (i) {
              final item = incidentsSgaList[i];
              final article = item.extraData['reception']['article'];
              final name = (article is Map)
                  ? (article['short_desc']?.toString() ?? '')
                  : '';
              final saved = item.currentTotal ?? 0;
              final ctrl = _rowControllers[item.id] ??
                  TextEditingController(text: saved.toString());
              _rowControllers[item.id!] = ctrl;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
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
              );
            }),
          ),
          const SizedBox(height: 12),
        ],
        // Selector cargado desde API
        _loadingOptions
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: LinearProgressIndicator(),
              )
            : SelectComponent(
                label: 'Seleccionar el almacén de destino',
                items: _buildItems(_apiOptions),
                value: _selectedOption,
                onChanged: (v) => setState(() => _selectedOption = v),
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
            padding: EdgeInsets.all(12.0),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber,
                        color: Theme.of(context).colorScheme.onSecondary),
                    SizedBox(width: 8),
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
                Text(
                  'la orden pasara a estado Recibido cuando el otro almacen confirme que ha sido recibido',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ],
      goBack: true,
      codeTitle: 'Crossdoking SGA',
      listWidgetBaseAppBar: [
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
