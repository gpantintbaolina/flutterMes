import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/validators.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';

class GmaoReportMermaList extends StatefulWidget {
  const GmaoReportMermaList({super.key});

  @override
  State<GmaoReportMermaList> createState() => _CaeWorkersListState();
}

class _CaeWorkersListState extends State<GmaoReportMermaList> {
  TextEditingController durationDowntime = TextEditingController();
  TextEditingController decrease = TextEditingController();
  TextEditingController description = TextEditingController();
  bool reloader = true;
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  handleCreateSender(Map element) async {
    print(element);
    try {
      final formData = FormData.fromMap({
        'maintenance_order2_id': element['#_parent']['id'],
        'duration_downtime': durationDowntime.text,
        'decrease': decrease.text,
        'description': description.text
      });
      if (mounted) {
        await GetHttpClientCustom().postDio(
            context: context,
            urlPath: 'api/v1/gmao/dowmtimeDecrease',
            jsonData: formData);
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Reporte actualizado'));
        // ignore: use_build_context_synchronously
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  handleUpdate(Map element) async {
    try {
      final id = element['#_downtime_decreases']['id'];
      final formData = FormData.fromMap({
        'maintenance_order2_id': element['#_parent']['id'],
        'duration_downtime': durationDowntime.text,
        'decrease': decrease.text,
        'description': description.text,
        '_method': 'PUT'
      });
      if (mounted) {
        await GetHttpClientCustom().postDio(
            context: context,
            urlPath: 'api/v1/gmao/dowmtimeDecrease/$id',
            jsonData: formData);
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalSuccessful('Reporte actualizado'));
        // ignore: use_build_context_synchronously
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return MesDataTablePage(
        codeTitle: 'Reportes de Paro y Merma',
        urlGet: 'api/v1/gmao/order2/list',
        moreFilters: '&status=finished',
        reload: reloader,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        onClick: (element) async {
          setState(() {
            durationDowntime.text = element?['#_downtime_decreases']
                        ?['duration_downtime']
                    .toString() ??
                '';
            description.text =
                element?['#_downtime_decreases']?['description'].toString() ??
                    '';
            decrease.text =
                element?['#_downtime_decreases']?['decrease'].toString() ?? '';
          });
          await showDialogComponent(context,
              title: const TitleComponent(
                textContent: 'Formulario',
                size: 16,
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFieldComponent(
                      keyboardType: TextInputType.number,
                      label: 'Tiempo de paro (min)',
                      controller: durationDowntime,
                      validator: Validators().noNullField,
                      formattings: [FilteringTextInputFormatter.digitsOnly],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: TextFieldComponent(
                        keyboardType: TextInputType.number,
                        label: 'Kilos de merma (Kg)',
                        controller: decrease,
                        validator: Validators().noNullField,
                        formattings: [FilteringTextInputFormatter.digitsOnly],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: TextFieldComponent(
                        label: 'Comentarios',
                        controller: description,
                        validator: Validators().noNullField,
                      ),
                    ),
                    ButtonElevatorComponent(
                      onPressed: () {
                        if (formKey.currentState?.validate() == true) {
                          print(element);
                          if (element?['#_downtime_decreases']?['id'] != null) {
                            handleUpdate(element);
                          } else {
                            handleCreateSender(element);
                          }
                        }
                      },
                      child: 'Enviar',
                      colorString: Theme.of(context).colorScheme.onSecondary,
                    )
                  ],
                ),
              ));
          setState(() {
            reloader = !reloader;
            durationDowntime.text = '';
            decrease.text = '';
            description.text = '';
          });
        },
        format: (element) {
          print(element);
          return {
            'ID de la orden': element['id'],
            'Tiempo de paro': element?['downtime_decreases']
                        ?['duration_downtime'] !=
                    null
                ? '${element?['downtime_decreases']?['duration_downtime']}min'
                : '',
            'KG de merma': element?['downtime_decreases']?['decrease'] != null
                ? '${element?['downtime_decreases']?['decrease']}Kg'
                : '',
            'Nota de paro y merma':
                element?['downtime_decreases']?['description'] ?? '',
            '#_downtime_decreases': element['downtime_decreases'],
            '#_parent': element
          };
        },
      );
    });
  }
}
