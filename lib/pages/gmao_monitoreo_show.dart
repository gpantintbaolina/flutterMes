import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/expansion_tile_component.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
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
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/hooks/validators.dart';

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

  handleInit() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/gmao/monitoring/${widget.gmaoMonitoreoInterface.id}',
      );

      setState(() {
        gmaoMonitoreoInterfaceFull =
            GmaoMonitoreoInterface.fromJson(response['data']);
      });
      // final register = response['data'];
      setState(() {
        codeController.text = gmaoMonitoreoInterfaceFull!.code!;
        creatorName.text = gmaoMonitoreoInterfaceFull!.creatorName!;
        name.text = gmaoMonitoreoInterfaceFull!.name!;
        nameOfApprover.text = gmaoMonitoreoInterfaceFull!.nameOfApprover!;
        registrationDate.text = gmaoMonitoreoInterfaceFull!.registrationDate!;
        version.text = gmaoMonitoreoInterfaceFull!.version!;
      });
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  mountedSend() {
    snackBarFinalSucessFull(context: context, e: 'Monitoreo enviado con éxito');
    Navigator.popUntil(context, ModalRoute.withName('/gmaoPendingList')

        // Condición para mantener la ruta
        );
  }

  handleSend() async {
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

    final form = {
      'maintenance_order2_id': widget.idOrder,
      'monitoring_template_id': gmaoMonitoreoInterfaceFull!.id,
      'log_points': preform02
    };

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

  List<Widget> listMediciones() {
    if (gmaoMonitoreoInterfaceFull == null) return [];

    return gmaoMonitoreoInterfaceFull!.gmaoTemplatePointsGruped.map(
      (e) {
        final List<String> keys = [
          'Punto de medición',
          'Parámetro de medición',
          'Valor esperado',
          'Valor mínimo',
          'Valor máximo',
          'Respuesta',
        ];

        List<TextInputFormatter>? formatingMediciones(int? parameterTypeId) {
          if (parameterTypeId == null) return null;
          switch (parameterTypeId) {
            case 2:
            case 3:
              return [NumericTextInputFormatter()];
            default:
              return null;
          }
        }

        final List<List<dynamic>> values = e.templatePointsGroupeds.map(
          (ex) {
            return [
              ex.parameterName,
              ex.unitOfMeasurement ?? '',
              ex.valueExpect ?? '',
              ex.valueMin ?? '',
              ex.valueMax ?? '',
              ex.gmaoMonitoreoSelector == null
                  ? SizedBox(
                      width: 150,
                      child: TextFieldComponent(
                        label: '',
                        controller: ex.controller,
                        formattings: formatingMediciones(ex.parameterTypeId),
                        keyboardType: ex.parameterTypeId != null &&
                                (ex.parameterTypeId == 2 ||
                                    ex.parameterTypeId == 3)
                            ? TextInputType.number
                            : TextInputType.text,
                        validator:
                            ex.isRequired() ? Validators().noNullField : null,
                      ),
                    )
                  : SizedBox(
                      width: 150,
                      child: SelectComponent(
                        label: '',
                        items: ex
                            .gmaoMonitoreoSelector!.gmaoMonitereoSelectorOption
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
                        },
                        value: ex.gmaoMonitoreoSelector!.choiced,
                        validator:
                            ex.isRequired() ? Validators().noNullField : null,
                      ),
                    )
            ];
          },
        ).toList();

        return ExpansionTileComponent(
            childTitle: TitleComponent(
              textContent: e.name!,
              size: 12,
            ),
            children: List.generate(values.length, (index) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: ItemMesDataTable(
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
              );
            }));
      },
    ).toList();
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
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      goBack: true,
      keyForm: keyForm,
      listWidgetBaseAppBar: [
        ButtonIconComponent(
            color: Theme.of(context).colorScheme.onSecondary,
            icon: Icons.send,
            onPressed: () async {
              final List<GmaoTemplatePointsGrupedParamsInterface> listExpanded =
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
              print('$validator');
              if (keyForm.currentState?.validate() == true &&
                  validator.isEmpty) {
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
                                    print('Finalizado');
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
        ...listMediciones()
      ],
    );
  }
}
