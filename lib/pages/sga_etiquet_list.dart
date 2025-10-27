import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class SgaEtiquetList extends StatefulWidget {
  const SgaEtiquetList({super.key});

  @override
  State<SgaEtiquetList> createState() => _SgaEtiquetListState();
}

class _SgaEtiquetListState extends State<SgaEtiquetList> {
  bool reloder = false;

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Etiquetas SGA',
      urlGet: 'api/v1/sga/etiquetv2',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [],
      onClick: (element) async {},
      format: (element) {
        final nameJSon = jsonDecode(element?['delivery_note']?['meta']);
        return {
          'gp_id': element?['id'] ?? '',
          'Articulo': nameJSon?['descripcion'] ?? '',
          'Estado': 'Pendiente',
          'Usuario que validó': element?['user']?['fullName'] ?? '',
          'Fecha de recepción': element?['date'] ?? '',
          'Daños de empaque': element?['packaging_damage'] == 1 ? 'Si' : 'No ',
          'Cantidad de etiquetas': element?['labels_to_print'] ?? '',
          'Articulos validados': element?['validated_count'] ?? '',
          'Discrepancia de precio':
              element?['price_discrepancy'] == 1 ? 'Si' : 'No',
          'Exceso de albarán':
              element?['excess_delivery_note'] == 1 ? 'Si' : 'No',
          'Acciones': Column(children: [
            ButtonElevatorComponent(
                child: 'Imprimir Etiquetas',
                colorString: Theme.of(context).colorScheme.primary,
                colorBg: Theme.of(context).colorScheme.surface,
                onPressed: () async {
                  RoutesV2().sgaReceptions(
                    context: context,
                    justPrint: true,
                    idForm: element['id'],
                  );
                }),
          ]),
        };
      },
    );
  }
}
