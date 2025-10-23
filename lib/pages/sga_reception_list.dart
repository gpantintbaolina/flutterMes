import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class SgaReceptionList extends StatefulWidget {
  const SgaReceptionList({super.key});

  @override
  State<SgaReceptionList> createState() => _SgaReceptionListState();
}

class _SgaReceptionListState extends State<SgaReceptionList> {
  bool reloder = false;
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Recepciones SGA',
      urlGet: 'api/v1/sga/receptionsv2',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [
        ButtonIconComponent(
            color: Theme.of(context).colorScheme.onSecondary,
            icon: Icons.add,
            onPressed: () async {
              await RoutesV2().sgaReceptions(
                context: context,
              );
              setState(() {
                reloder = !reloder;
              });
            })
      ],
      onClick: (element) async {
        if (element['Estado'] == 'Pendiente') {
          await RoutesV2().sgaReceptions(
            context: context,
            idForm: element['gp_id'],
          );
          setState(() {
            reloder = !reloder;
          });
        } else {
          snackBarFinalErrorFull(
              context: context, e: 'La recepción ya está completada');
          return;
        }
      },
      format: (element) {
        final nameJSon = jsonDecode(element?['delivery_note']?['meta']);
        return {
          'gp_id': element?['id'] ?? '',
          'Articulo': nameJSon?['descripcion'] ?? '',
          'Estado': element?['filled'] == true ? 'Completado' : 'Pendiente',
          'Usuario que validó': element?['user']?['fullName'] ?? '',
          'Fecha de recepción': element?['date'] ?? '',
          'Daños de empaque': element?['packaging_damage'] == 1 ? 'Si' : 'No ',
          'Cantidad de etiquetas': element?['labels_to_print'] ?? '',
          'Articulos validados': element?['validated_count'] ?? '',
          'Discrepancia de precio':
              element?['price_discrepancy'] == 1 ? 'Si' : 'No',
          'Exceso de albarán':
              element?['excess_delivery_note'] == 1 ? 'Si' : 'No',
        };
      },
    );
  }
}
