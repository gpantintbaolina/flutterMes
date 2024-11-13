import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_button_with_icon_bool.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class GmaoOperationsPage extends StatefulWidget {
  const GmaoOperationsPage({super.key});

  @override
  State<GmaoOperationsPage> createState() => _GmaoOperationsPageState();
}

class _GmaoOperationsPageState extends State<GmaoOperationsPage> {
  final List<String> labels = [
    'En proceso',
    'Todos',
    // 'En Pausa',
    // 'Por iniciar',
    // 'Fin de jornada'
    // 'Finalizado',
  ];
  String all = 'En proceso';
  String simpleFilter = '';
  String urlGetDynamic = 'api/v1/gmao/order2/app/list';

  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return MesDataTablePage(
        codeTitle: 'Operaciones',
        urlGet: urlGetDynamic,
        simpleFilter: simpleFilter,
        longstring: 50,
        coloring: ColorsCards(key: 'gp_state', colors: {
          'Completada': Colors.green,
          'En Ejecución': Colors.purple,
          'En Pausa': Colors.purple,
          'Fin de Jornada': Colors.purple,
          'Anulada': Colors.redAccent,
          'Rechazo Epis': Colors.redAccent,
          'Por iniciar': Colors.blue,
          'Finalizado': Colors.blueGrey,
        }),
        onClick: (element) {
          context
              .go('/auth/module/gmao_view_technical/edit/${element['gp_id']}');
        },
        listHeadersWidgets: [
          Wrap(
            runSpacing: -5,
            spacing: -5,
            children: [
              TextButtonWithIconBool(
                  label: labels[0],
                  onClick: (a) {
                    setState(() {});
                    urlGetDynamic = 'api/v1/gmao/order2/app/list';
                    all = labels[0];
                    // handleReload(mesDataTableTools);
                  },
                  enable: all == labels[0]),
              TextButtonWithIconBool(
                  label: labels[1],
                  onClick: (a) {
                    setState(() {
                      urlGetDynamic = 'api/v1/gmao/order2/list';
                      all = labels[1];
                    });
                    // handleReload(mesDataTableTools);
                  },
                  enable: all == labels[1]),
            ],
          )
        ],
        format: (element) {
          return {
            'gp_id': element['id'] ?? '',
            'gp_hours_estimated': element['estimated_time'] ?? '',
            'Solicitante': element['staff']?['fullname'] ?? '',
            'MSDRLS07': element['individual']['asset']['name_asset'] ?? '',
            'gp_priority': element['priority']?['name_priority'] ?? '',
            'Fecha de inicio estimada': element['start_date'] ?? '',
            'MSINPUT05': element['description_order'] ?? '',
            'Tipo de mantenimiento':
                element['type']?['name_maintenancetype'] ?? '',
            'gp_state': element['status']?['name_status'] ?? ''
          };
        },
      );
    });
  }
}
