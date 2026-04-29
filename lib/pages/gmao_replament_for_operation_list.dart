import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/text_button_with_icon.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/final/error_message.dart';
// import 'package:go_router/go_router.dart';

class GmaoRemplamentForOperationPage extends StatefulWidget {
  final int id;
  final int idOrder;
  const GmaoRemplamentForOperationPage(
      {super.key, required this.id, required this.idOrder});

  @override
  State<GmaoRemplamentForOperationPage> createState() =>
      _GmaoRemplamentForOperationPageState();
}

class _GmaoRemplamentForOperationPageState
    extends State<GmaoRemplamentForOperationPage> {
  DateTime dateSelect = DateTime.now();
  List listing = [];
  @override
  Widget build(BuildContext context) {
    return PopScope(
      child: MesDataTablePage(
        // padding: 0,

        listHeadersWidgets: [
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButtonWithIcon(
                    label: 'Fecha',
                    icon: Icons.schedule,
                    onClick: () async {
                      final DateTime? datePick = await datePickerCustom(context,
                          initialDate: dateSelect);
                      if (datePick != null) {
                        setState(() {
                          dateSelect = datePick;
                        });
                      }
                    },
                  ),
                  SizedBox(
                    width: 100,
                    child: ButtonElevatorComponent(
                      onPressed: () async {
                        final List isOneValidate = listing.where((element) {
                          return element['#select'] == true &&
                              element['#amount'] > 0;
                        }).toList();
                        if (listing.isEmpty || isOneValidate.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              snackBarFinalError(
                                  'Debes seleccionar repuestos y la cantidad de repuestos debe ser mayor a 0'));
                        } else {
                          final List forBackend = [];
                          for (var element in isOneValidate) {
                            forBackend.add({
                              'sp_id': element['gp_id'],
                              'quantity': element['#amount']
                            });
                          }
                          try {
                            await GetHttpClientCustom().postDio(
                                context: context,
                                urlPath: 'api/v1/gmao/spDemand/create',
                                jsonData: FormData.fromMap({
                                  'mo_id': widget.idOrder.toString(),
                                  'retirement_date':
                                      dateSelect.toString().split(' ')[0],
                                  'sp_array': jsonEncode(forBackend)
                                }));
                            if (mounted) {
                              // ignore: use_build_context_synchronously
                              ScaffoldMessenger.of(context).showSnackBar(
                                  snackBarFinalSuccessful(
                                      'Recambio solicitado'));
                              // ignore: use_build_context_synchronously
                              Navigator.pop(context);
                            }
                          } on DioException catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  snackBarFinalError(errorMessage(e)));
                            }
                          }
                        }
                      },
                      child: 'Enviar',
                      // colorBg: Theme.of(context).colorScheme.outline,
                      colorString: Theme.of(context).colorScheme.surface,
                    ),
                  )
                ],
              ),
              TextSingleComponent(
                  textContent:
                      'Fecha seleccionada: ${dateSelect.toString().split(' ')[0]}'),
            ],
          ),
        ],
        listAll: true,
        urlGet: 'api/v1/gmao/spasset/${widget.id}',
        codeTitle: 'Solicitar Recambios',
        countItem: true,
        showSearch: false,
        countHandler: (a) {
          setState(() {
            listing = a;
          });
        },
        select: true,
        selectHandler: (a) {
          setState(() {
            listing = a;
          });
        },
        format: (a) {
          return {
            'gp_id': a['id'],
            'Nombre': a['name'],
            'Número de serie': a?['serial_number'] ?? '',
            'Categoria': a?['category']?['name'],
            'Proveedor': a?['provider']?['name'] ?? '',
            'Almacen': a?['location']?['codeCompany'] ?? '',
            '#amount': a['stock_max'],
            '#select': false,
          };
        },
      ),
    );
  }
}
