import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/button_filled_icon_text_component.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/carousel_slider_component.dart';
import 'package:flutter_application_1/components/checkbox_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_child_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/border_configs.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_monitoreo_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_template_points_gruped_params_interface.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:provider/provider.dart';

class GmaoMonitoreoShow extends StatefulWidget {
  final GmaoMonitoreoInterface gmaoMonitoreoInterface;
  final Function handleSend;
  final int idOrder;
  const GmaoMonitoreoShow(
      {super.key,
      required this.idOrder,
      required this.gmaoMonitoreoInterface,
      required this.handleSend});

  @override
  State<GmaoMonitoreoShow> createState() => _GmaoMonitoreoShowState();
}

class _GmaoMonitoreoShowState extends State<GmaoMonitoreoShow> {
  GmaoMonitoreoInterface? gmaoMonitoreoInterfaceFull;
  TextEditingController codeController = TextEditingController();
  TextEditingController creatorName = TextEditingController();
  TextEditingController name = TextEditingController();
  TextEditingController nameOfApprover = TextEditingController();
  TextEditingController registrationDate = TextEditingController();
  TextEditingController version = TextEditingController();
  TextEditingController notes = TextEditingController();
  GlobalKey<FormState> keyForm = GlobalKey<FormState>();
  PageController carouselController = PageController();
  String? selectedGroupKey;
  bool justRequired = false;
  bool _sentOnExit = false;
  bool _changingGroup = false;
  // Se marca en dispose(): durante dispose() `mounted` sigue siendo true
  // (solo pasa a false después, en unmount()), así que no sirve para saber
  // si el árbol ya se está desmontando. Con esta bandera evitamos usar
  // Provider.of(context) cuando la persistencia se dispara desde dispose().
  bool _isDisposing = false;
  String _cachedToken = '';
  String _cachedTenant = '';
  handleInit() async {
    final sp = Provider.of<SharedPreferencesProvider>(context, listen: false);
    _cachedToken = sp.tokenUser ?? '';
    _cachedTenant = sp.tenant;
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/gmao/monitoring/${widget.gmaoMonitoreoInterface.id}',
      );
      print(response);
      setState(() {
        gmaoMonitoreoInterfaceFull =
            GmaoMonitoreoInterface.fromJson(response['data']);
      });
      // Precarga los valores previamente registrados (monitoreo parcial).
      await _loadRecordedValues();
      // final register = response['data'];
      setState(() {
        selectedGroupKey =
            gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped.isNotEmpty
                ? gmaoMonitoreoInterfaceFull!
                    .gmaoTemplatePointsGruped.first.groupKey
                : null;
        codeController.text = gmaoMonitoreoInterfaceFull!.code ?? '';
        creatorName.text = gmaoMonitoreoInterfaceFull!.creatorName ?? '';
        name.text = gmaoMonitoreoInterfaceFull!.name ?? '';
        nameOfApprover.text = gmaoMonitoreoInterfaceFull!.nameOfApprover ?? '';
        registrationDate.text =
            gmaoMonitoreoInterfaceFull!.registrationDate ?? '';
        version.text = gmaoMonitoreoInterfaceFull!.version ?? '';
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  /// Consulta el endpoint de datos preguardados del monitoreo para la orden
  /// actual y precarga en el formulario los valores parcialmente registrados.
  Future<void> _loadRecordedValues() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/monitoring/log/order/${widget.idOrder}',
      );
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        _prefillRecordedValues(data);
      }
    } on DioException catch (e) {
      // Sin datos previos (404) o error de red: se continúa con el formulario vacío.
      print('Sin datos preguardados del monitoreo: $e');
    }
  }

  /// Precarga en el formulario los valores ya registrados que llegan en
  /// `grouped_points` (cuando el monitoreo se realizó de forma parcial).
  /// Empareja cada parámetro por su `id` con el punto de plantilla
  /// correspondiente y rellena el controlador o el selector.
  void _prefillRecordedValues(Map<String, dynamic> data) {
    if (gmaoMonitoreoInterfaceFull == null) return;
    final groupedPoints = data['grouped_points'];
    if (groupedPoints is! List) return;

    // Mapa: id de parámetro -> valor registrado.
    final Map<int, dynamic> recordedById = {};
    for (final group in groupedPoints) {
      final parameters = group is Map ? group['parameters'] : null;
      if (parameters is! List) continue;
      for (final param in parameters) {
        if (param is! Map) continue;
        final id = param['id'];
        if (id is int) {
          recordedById[id] = param['recorded_value'];
        }
      }
    }
    if (recordedById.isEmpty) return;

    final List<GmaoTemplatePointsGrupedParamsInterface> allPoints =
        gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
            .map((e) => e.templatePointsGroupeds)
            .expand((element) => element)
            .toList();

    for (final point in allPoints) {
      if (!recordedById.containsKey(point.id)) continue;
      final value = recordedById[point.id];
      if (value == null || value.toString().isEmpty) continue;
      if (point.gmaoMonitoreoSelector != null) {
        point.gmaoMonitoreoSelector!.updateChoiced(value);
      } else {
        point.controller.text = value.toString();
      }
    }

    if (mounted) setState(() {});
  }

  mountedSend() {
    snackBarFinalSucessFull(context: context, e: 'Monitoreo enviado con éxito');
    Navigator.popUntil(context, ModalRoute.withName('/gmaoPendingList')

        // Condición para mantener la ruta
        );
  }

  Map<String, dynamic>? _buildFormData() {
    if (gmaoMonitoreoInterfaceFull == null) return null;
    final List<GmaoTemplatePointsGrupedParamsInterface> listExpanded =
        gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
            .map(
              (e) => e.templatePointsGroupeds,
            )
            .expand((element) => element)
            .toList();
    final preform01 = listExpanded.map(
      (e) {
        return {
          'monitoring_template_point_id': e.id,
          'recorded_value': e.gmaoMonitoreoSelector == null
              ? e.controller.text
              : e.gmaoMonitoreoSelector!.choiced,
        };
      },
    ).toList();

    final preform02 = preform01.map(
      (e) {
        return e['recorded_value'] == null || e['recorded_value'] == ''
            ? {
                'monitoring_template_point_id':
                    e['monitoring_template_point_id'],
              }
            : e;
      },
    ).toList();

    return {
      'maintenance_order2_id': widget.idOrder,
      'monitoring_template_id': gmaoMonitoreoInterfaceFull!.id,
      'log_points': preform02
    };
  }

  Future<void> _sendMonitoringDataOnExit([BuildContext? ctx]) async {
    if (_sentOnExit) return;
    _sentOnExit = true;
    await _persistMonitoringData(ctx);
  }

  /// Persiste el estado actual del monitoreo sin marcar el "envío de salida".
  /// Se usa al cambiar de monitoreo/activo para guardar la info previa.
  Future<void> _persistMonitoringData([BuildContext? ctx]) async {
    final form = _buildFormData();
    if (form == null) return;
    // Si no hay context vivo (p.ej. llamado desde dispose()), no se puede
    // usar Provider.of(context): el árbol de elementos ya se está
    // desmontando y la búsqueda de ancestro no es segura. En ese caso se usa
    // el token/tenant cacheados en handleInit() para no depender de context.
    // OJO: `mounted` sigue siendo true durante dispose(), por eso se usa
    // además la bandera `_isDisposing`.
    final bool hasLiveContext = !_isDisposing && (ctx != null || mounted);
    try {
      if (hasLiveContext) {
        final a = await GetHttpClientCustom().postDio(
          context: ctx ?? context,
          loader: false,
          urlPath: 'api/v1/gmao/monitoring/log/update',
          jsonData: FormData.fromMap(form),
        );
        print('Monitoreo persistido: $a');
      } else {
        final a = await GetHttpClientCustom().postDioWithToken(
          token: _cachedToken,
          tenant: _cachedTenant,
          urlPath: 'api/v1/gmao/monitoring/log/update',
          jsonData: FormData.fromMap(form),
        );
        print('Monitoreo persistido (sin contexto): $a');
      }
    } on DioException catch (e) {
      print('Error al persistir monitoreo: $e');
    }
  }

  handleSend() async {
    final form = _buildFormData();
    if (form == null) return;
    _sentOnExit = true;

    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postDio(
          context: context,
          // loader: false,
          urlPath: 'api/v1/gmao/monitoring/log?uid=gmao_view_technical',
          jsonData: FormData.fromMap(form));

      mountedSend();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  List<Padding> listMediciones() {
    if (gmaoMonitoreoInterfaceFull == null) return [];
    final justFormWithThisAsset =
        gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped.where((e) {
      return e.groupKey == selectedGroupKey;
    });

    final List<List<Padding>> medicionesForm = justFormWithThisAsset.map(
      (e) {
        final List<String> keys = [
          'Punto de medición',
          'Parámetro de medición',
          'Tipo de parámetro',
          'Valor esperado',
          'Valor mínimo',
          'Valor máximo',
          'Respuesta',
        ];

        List<TextInputFormatter>? formatingMediciones(int? parameterTypeId) {
          switch (parameterTypeId) {
            case 2:
              return [FilteringTextInputFormatter.digitsOnly];
            case 3:
              return [NumericTextInputFormatter()];
            default:
              return null;
          }
        }

        Widget buildRespuestaField(GmaoTemplatePointsGrupedParamsInterface ex) {
          switch (ex.parameterTypeId) {
            case 6:
              return SizedBox(
                width: 150,
                child: SelectComponent(
                  label: '',
                  focusNode: ex.focusNode,
                  items: ex.gmaoMonitoreoSelector!.gmaoMonitereoSelectorOption
                      .map((exx) => DropdownMenuItem(
                            value: exx.optionName,
                            child: TextSingleComponent(
                                textContent: exx.optionName),
                          ))
                      .toList(),
                  onChanged: (a) {
                    setState(() {
                      ex.gmaoMonitoreoSelector!.updateChoiced(a);
                    });
                    searchNext();
                  },
                  value: ex.gmaoMonitoreoSelector!.choiced,
                  validator: ex.isRequired() ? Validators().noNullField : null,
                ),
              );
            case 5:
              return SizedBox(
                width: 150,
                child: TextFieldComponent(
                  label: '',
                  controller: ex.controller,
                  focusNode: ex.focusNode,
                  readOnly: true,
                  onTap: () async {
                    final date = await datePickerCustom(context);
                    if (date != null) {
                      setState(() {
                        ex.controller.text =
                            '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                      });
                      searchNext();
                    }
                  },
                  validator: ex.isRequired() ? Validators().noNullField : null,
                ),
              );
            default:
              return SizedBox(
                width: 150,
                child: TextFieldComponent(
                  label: '',
                  controller: ex.controller,
                  focusNode: ex.focusNode,
                  formattings: formatingMediciones(ex.parameterTypeId),
                  keyboardType:
                      ex.parameterTypeId == 2 || ex.parameterTypeId == 3
                          ? TextInputType.number
                          : TextInputType.text,
                  onChanged: (a) {
                    setState(() {});
                  },
                  onFieldSubmitted: (p0) {
                    searchNext();
                  },
                  validator: ex.isRequired() ? Validators().noNullField : null,
                ),
              );
          }
        }

        final List<GmaoTemplatePointsGrupedParamsInterface> listRequired =
            justRequired
                ? e.templatePointsGroupeds.where(
                    (ex) {
                      return ex.isRequired();
                    },
                  ).toList()
                : e.templatePointsGroupeds;
        final List<List<dynamic>> values = listRequired.map(
          (ex) {
            return [
              ex.parameterName,
              ex.unitOfMeasurement ?? '',
              ex.parameterType != null ? ex.parameterType!.description : '',
              ex.valueExpect ?? '',
              ex.valueMin ?? '',
              ex.valueMax ?? '',
              buildRespuestaField(ex)
            ];
          },
        ).toList();
        final widgetChildMin = List.generate(values.length, (index) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8),
            child: Column(
              children: [
                TitleComponent(
                  textContent: index.toString(),
                  size: 14,
                ),
                ItemMesDataTable(
                  setState: setState,
                  listCard: [],
                  element: {},
                  border: borderSetDefault(context: context),
                  colorSet: Theme.of(context).colorScheme.onSecondary,
                  rowRaw: listFlex(
                      keys: keys,
                      values: values[index],
                      context: context,
                      colorString: Theme.of(context).colorScheme.primary,
                      longString: 300),
                ),
              ],
            ),
          );
        }).toList();
        return widgetChildMin;
      },
    ).toList();
    return medicionesForm.expand((element) => element).toList();
  }

  searchNext() async {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    final List<GmaoTemplatePointsGrupedParamsInterface> listExpanded =
        gmaotemplate01.expand((element) => element).toList();

    final validator = listExpanded.where(
      (element) {
        if (justRequired) {
          if (element.isRequired()) {
            if (element.gmaoMonitoreoSelector == null) {
              return element.controller.text.isEmpty;
            } else {
              return element.gmaoMonitoreoSelector!.choiced == null;
            }
          }
          return false;
        } else {
          if (element.gmaoMonitoreoSelector == null) {
            return element.controller.text.isEmpty;
          } else {
            return element.gmaoMonitoreoSelector!.choiced == null;
          }
        }
      },
    );
    if (validator.isNotEmpty) {
      final List<GmaoTemplatePointsGrupedParamsInterface> listMeditions =
          findFirstsMeditionWhere(groupKey: validator.first.groupKey);
      final int currentPage = listMeditions
          .indexWhere((element) => element.id == validator.first.id);

      // print(listMeditions);
      setState(() {
        selectedGroupKey = validator.first.groupKey;
      });
      await carouselController.animateToPage(currentPage,
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      if (mounted) {
        _sendMonitoringDataOnExit(context);
      }
      // if (mounted) {
      //   FocusScope.of(context).requestFocus(validator.first.focusNode);
      // }
    }

    // setState(() {
    // });
  }

  List<GmaoTemplatePointsGrupedParamsInterface> findFirstsMeditionWhere(
      {required String groupKey}) {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    return gmaotemplate01
        .where((e) => e.first.groupKey == groupKey)
        .expand((element) => element)
        .toList();
  }

  List<GmaoTemplatePointsGrupedParamsInterface> listRequiredFormsByAsset(
      {required String groupKey}) {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    final List<GmaoTemplatePointsGrupedParamsInterface> filter01 =
        gmaotemplate01
            .where((e) => e.first.groupKey == groupKey)
            .expand((element) => element)
            .toList();
    final validator = filter01.where(
      (element) {
        if (element.isRequired()) {
          if (element.gmaoMonitoreoSelector == null) {
            return element.controller.text.isNotEmpty;
          } else {
            return element.gmaoMonitoreoSelector!.choiced != null;
          }
        }
        return false;
      },
    ).toList();
    return validator;
  }

  List<GmaoTemplatePointsGrupedParamsInterface> listRequiredFormsAll() {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    final List<GmaoTemplatePointsGrupedParamsInterface> filter01 =
        gmaotemplate01.expand((element) => element).toList();
    final validator = filter01.where(
      (element) {
        if (element.isRequired()) {
          if (element.gmaoMonitoreoSelector == null) {
            return element.controller.text.isNotEmpty;
          } else {
            return element.gmaoMonitoreoSelector!.choiced != null;
          }
        }
        return false;
      },
    ).toList();
    return validator;
  }

  List<GmaoTemplatePointsGrupedParamsInterface> listFormsAllByAsset(
      {required String groupKey}) {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    final List<GmaoTemplatePointsGrupedParamsInterface> filter01 =
        gmaotemplate01
            .where((e) => e.first.groupKey == groupKey)
            .expand((element) => element)
            .toList();
    final validator = filter01.where(
      (element) {
        if (element.gmaoMonitoreoSelector == null) {
          return element.controller.text.isNotEmpty;
        } else {
          return element.gmaoMonitoreoSelector!.choiced != null;
        }
      },
    ).toList();
    return validator;
  }

  List<GmaoTemplatePointsGrupedParamsInterface> listFormsAll() {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    final List<GmaoTemplatePointsGrupedParamsInterface> filter01 =
        gmaotemplate01.expand((element) => element).toList();
    final validator = filter01.where(
      (element) {
        if (element.gmaoMonitoreoSelector == null) {
          return element.controller.text.isNotEmpty;
        } else {
          return element.gmaoMonitoreoSelector!.choiced != null;
        }
      },
    ).toList();
    return validator;
  }

  List<GmaoTemplatePointsGrupedParamsInterface>
      findFirstsMeditionJustRequiredWhere({required String groupKey}) {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    return gmaotemplate01
        .where((e) => e.first.groupKey == groupKey)
        .expand((element) => element)
        .where((element) => element.isRequired())
        .toList();
  }

  List<GmaoTemplatePointsGrupedParamsInterface>
      findFirstsMeditionJustRequiredWhereAll() {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    return gmaotemplate01
        .expand((element) => element)
        .where((element) => element.isRequired())
        .toList();
  }

  List<GmaoTemplatePointsGrupedParamsInterface> findFirstsMeditionWhereAll() {
    final gmaotemplate01 = gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
        .map(
          (e) => e.templatePointsGroupeds,
        )
        .toList();
    return gmaotemplate01.expand((element) => element).toList();
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    // print(widget.gmaoMonitoreoInterface);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      handleInit();
    });
  }

  @override
  void dispose() {
    print('dispose gmaoMonitoreoShow');
    _isDisposing = true;
    _sendMonitoringDataOnExit();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _sendMonitoringDataOnExit();
        if (context.mounted) Navigator.pop(context);
      },
      child: ScaffoldGetAssetsComponent(
        goBack: true,
        keyForm: keyForm,
        codeTitle: 'Monitoreo',
        listWidgetBaseAppBar: [
          ButtonIconComponent(
              color: Theme.of(context).colorScheme.onSecondary,
              icon: Icons.send,
              onPressed: () async {
                final List<GmaoTemplatePointsGrupedParamsInterface>
                    listExpanded =
                    gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
                        .map(
                          (e) => e.templatePointsGroupeds,
                        )
                        .expand((element) => element)
                        .toList();

                final validator = listExpanded.where(
                  (element) {
                    if (element.isRequired()) {
                      if (element.gmaoMonitoreoSelector == null) {
                        return element.controller.text.isEmpty;
                      } else {
                        return element.gmaoMonitoreoSelector!.choiced == null;
                      }
                    }
                    return false;
                  },
                ).toList();

                if (keyForm.currentState?.validate() == true) {
                  final a = await showDialogComponent(context,
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.warning,
                            size: 100,
                          ),
                          TitleComponent(
                            textContent:
                                '¿Está seguro que desea finalizar la orden?',
                            size: 16,
                          ),
                          TextSingleComponent(
                              textContent:
                                  'Asegurese que todos los datos han sido llenados ya que esta acción no se puede deshacer'),
                          ButtonElevatorComponent(
                            onPressed: () {
                              Navigator.pop(context, true);
                            },
                            child: 'Sí',
                            colorString:
                                Theme.of(context).colorScheme.onSecondary,
                          ),
                          ButtonElevatorComponent(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: 'Cancelar',
                            colorBg: Theme.of(context).colorScheme.onSurface,
                            colorString:
                                Theme.of(context).colorScheme.onSecondary,
                          ),
                        ],
                      ));
                  if (a != null && a == true) {
                    await showDialogComponent(
                      context,
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFieldComponent(
                            label: 'Notas',
                            controller: notes,
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Column(
                              // mainAxisAlignment:
                              //     MainAxisAlignment.spaceBetween,
                              children: [
                                ButtonElevatorComponent(
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                    onPressed: () async {
                                      Navigator.pop(context);
                                      await widget.handleSend(notes.text);
                                      handleSend();
                                    },
                                    child: 'Enviar'),
                                ButtonElevatorComponent(
                                    colorBg:
                                        Theme.of(context).colorScheme.onSurface,
                                    colorString:
                                        Theme.of(context).colorScheme.surface,
                                    onPressed: () {
                                      Navigator.pop(context);
                                    },
                                    child: 'Cancelar'),
                              ],
                            ),
                          )
                        ],
                      ),
                    );
                  }
                } else {
                  snackBarFinalErrorFull(
                      context: context, e: 'Faltan Campos por llenar');
                }
              })
        ],
        widgetList: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextFieldComponent(
              label: 'Nombre del monitoreo',
              validator: Validators().noNullField,
              controller: name,
              enabled: false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: TextFieldComponent(
              label: 'Elaborado por',
              controller: creatorName,
              enabled: false,
            ),
          ),
          TextFieldComponent(
            label: 'Aprobado por',
            controller: nameOfApprover,
            enabled: false,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: TextFieldComponent(
              label: 'Código',
              controller: codeController,
              enabled: false,
            ),
          ),
          Row(
            children: [
              Flexible(
                child: TextFieldComponent(
                  label: 'Versión',
                  controller: version,
                  enabled: false,
                ),
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: TextFieldComponent(
                    label: 'Fecha de registro',
                    controller: registrationDate,
                    enabled: false,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: TitleComponent(
              textContent: 'Mediciones',
              size: 22,
            ),
          ),
          // ...listMediciones()
          SelectComponent(
              label: gmaoMonitoreoInterfaceFull != null &&
                      gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
                          .every((e) => e.individualAssetId == null)
                  ? 'Grupo de medición'
                  : 'Activo',
              onChanged: (a) async {
                if (a == selectedGroupKey) return;
                // Muestra el loader mientras se guarda y se reconstruye el carrusel.
                setState(() => _changingGroup = true);
                // Guarda la info del monitoreo previo antes de cambiar al siguiente.
                await _persistMonitoringData(context);
                if (!mounted) return;
                setState(() {
                  selectedGroupKey = a;
                });
                // Oculta el loader una vez que el carrusel reconstruyó sus items.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _changingGroup = false);
                });
              },
              items: gmaoMonitoreoInterfaceFull == null
                  ? []
                  : gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped
                      .map((e) => selectChildComponent(
                          context: context,
                          value: e.groupKey,
                          textContent: e.name ?? ''))
                      .toList(),
              value: selectedGroupKey),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CheckboxComponent(
                      onChanged: (a) {
                        setState(() {
                          justRequired = !justRequired;
                        });
                      },
                      value: justRequired),
                  TextSingleComponent(
                      textContent: 'Mostrar Solo campos requeridos'),
                ],
              ),
            ],
          ),
          // TitleComponent(
          //   textContent: 'Campos llenados del activo actual',
          //   size: 16,
          // ),
          // Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16),
            child: selectedGroupKey == null
                ? TextSingleComponent(textContent: 'Cargando')
                : Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextSingleComponent(
                              textContent: 'Campos requeridos:'),
                          TextSingleComponent(
                            textContent:
                                '${listRequiredFormsAll().length}/${findFirstsMeditionJustRequiredWhereAll().length}',
                            fontWeight: FontWeight.bold,
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextSingleComponent(textContent: 'Campos totales:'),
                          TextSingleComponent(
                            textContent:
                                '${listFormsAll().length}/${findFirstsMeditionWhereAll().length}',
                            fontWeight: FontWeight.bold,
                          ),
                        ],
                      ),
                      Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextSingleComponent(
                              textContent: 'Campos requeridos del activo:'),
                          TextSingleComponent(
                            textContent:
                                '${listRequiredFormsByAsset(groupKey: selectedGroupKey ?? '').length}/${findFirstsMeditionJustRequiredWhere(groupKey: selectedGroupKey ?? '').length}',
                            fontWeight: FontWeight.bold,
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextSingleComponent(
                              textContent: 'Campos totales del activo:'),
                          TextSingleComponent(
                            textContent:
                                '${listFormsAllByAsset(groupKey: selectedGroupKey ?? '').length}/${findFirstsMeditionWhere(groupKey: selectedGroupKey ?? '').length}',
                            fontWeight: FontWeight.bold,
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          // Padding(
          //   padding: const EdgeInsets.symmetric(horizontal: 16.0),
          //   child:
          // ),
          _changingGroup
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              : CarouselSliderComponent(
                  items: listMediciones(),
                  pageSnapping: true,
                  viewportFraction: 1,
                  pageController: carouselController,
                ),
          ButtonFilledIconTextComponent(
              iconAlignment: IconAlignment.start,
              textContent: 'Buscar siguiente Medición',
              color: Theme.of(context).colorScheme.onSecondary,
              icon: Icons.search,
              onPressed: searchNext),
        ],
      ),
    );
  }
}
