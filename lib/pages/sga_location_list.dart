import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/config/routes.dart';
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
      listHeadersWidgets: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: SizedBox(
                width: 200,
                child: ButtonElevatorComponent(
                    child: 'Cross Docking',
                    colorString: Theme.of(context).colorScheme.primary,
                    colorBg: Theme.of(context).colorScheme.surface,
                    onPressed: () async {
                      await RoutesV2().sgaLocationsCrossDockingForm(
                        context: context,
                      );
                      setState(() {
                        reloder = !reloder;
                      });
                    }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: SizedBox(
                width: 200,
                child: ButtonElevatorComponent(
                    child: 'Agregar Ubicación',
                    colorString: Theme.of(context).colorScheme.primary,
                    colorBg: Theme.of(context).colorScheme.surface,
                    onPressed: () async {
                      await RoutesV2().sgaLocationsForm(
                        context: context,
                      );
                      setState(() {
                        reloder = !reloder;
                      });
                    }),
              ),
            )
          ],
        )
      ],
      onClick: (element) async {},
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'Albaran': element['id_albaran'],
          'Artículo': element?['article']?['short_desc'] ?? '',
          'Ultimo Usuario que validó albaran':
              element?['user']?['fullName'] ?? '',
          'Fecha de recepción': element?['date'] ?? '',
          'Articulos a guardar': element?['saved'] ?? '',
          // 'Acciones': Column(children: [
          //   ButtonElevatorComponent(
          //       child: 'Agregar Ubicación',
          //       colorString: Theme.of(context).colorScheme.primary,
          //       colorBg: Theme.of(context).colorScheme.surface,
          //       onPressed: () async {
          //         await RoutesV2().sgaLocationsForm(
          //           context: context,
          //           idArticle: element['sga_article_id'],
          //           amountArticles: element['saved'],
          //           idForm: element['id'],
          //         );
          //         setState(() {
          //           reloder = !reloder;
          //         });
          //       }),
          // ])
        };
      },
    );
  }
}
