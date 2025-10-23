import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';

import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class SgaLocationList extends StatefulWidget {
  const SgaLocationList({super.key});

  @override
  State<SgaLocationList> createState() => _SgaLocationListState();
}

class _SgaLocationListState extends State<SgaLocationList> {
  bool reloder = false;
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Ubicaciones SGA',
      urlGet: 'api/v1/sga/locationsv2',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [],
      onClick: (element) async {},
      format: (element) {
        final nameJSon = jsonDecode(element?['delivery_note']?['meta']);
        return {
          'gp_id': element?['id'] ?? '',
          'Articulo': nameJSon?['descripcion'] ?? '',
          'Usuario que validó': element?['user']?['fullName'] ?? '',
          'Fecha de recepción': element?['date'] ?? '',
          'Daños de empaque': element?['packaging_damage'] == 1 ? 'Si' : 'No ',
          'Articulos a guardar': element?['saved'] ?? '',
          'Acciones': Column(children: [
            ButtonElevatorComponent(
                child: 'Agregar Ubicación',
                colorString: Theme.of(context).colorScheme.primary,
                colorBg: Theme.of(context).colorScheme.surface,
                onPressed: () async {
                  await RoutesV2().sgaLocationsForm(
                    context: context,
                    idArticle: element['sga_article_id'],
                    amountArticles: element['saved'],
                    idForm: element['id'],
                  );
                  setState(() {
                    reloder = !reloder;
                  });
                }),
            ButtonElevatorComponent(
                child: 'Cross Docking',
                colorString: Theme.of(context).colorScheme.primary,
                colorBg: Theme.of(context).colorScheme.surface,
                onPressed: () async {
                  await RoutesV2().sgaLocationsCrossDockingForm(
                    context: context,
                    amountArticles: element['saved'],
                  );
                })
          ])
        };
      },
    );
  }
}
