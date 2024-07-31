import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_button_with_icon_bool.dart';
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
    'Todos',
    'Por iniciar',
    'Finalizado',
    'En Pausa',
    'Fin de jornada'
  ];
  String all = 'Todos';
  String simpleFilter = '';

  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return MesDataTablePage(
        codeTitle: 'Operaciones',
        urlGet: 'api/v1/gmao/order2/list',
        simpleFilter: simpleFilter,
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
                    setState(() {
                      all = labels[0];
                      simpleFilter = '';
                    });
                    // handleReload(mesDataTableTools);
                  },
                  enable: all == labels[0]),
              TextButtonWithIconBool(
                  label: labels[1],
                  onClick: (a) {
                    setState(() {
                      all = labels[1];
                      simpleFilter = labels[1];
                    });
                    // handleReload(mesDataTableTools);
                  },
                  enable: all == labels[1]),
              TextButtonWithIconBool(
                  label: labels[2],
                  onClick: (a) {
                    setState(() {
                      all = labels[2];
                      simpleFilter = labels[2];
                    });
                    // handleReload(mesDataTableTools);
                  },
                  enable: all == labels[2]),
              TextButtonWithIconBool(
                  label: labels[3],
                  onClick: (a) {
                    setState(() {
                      all = labels[3];
                      simpleFilter = labels[3];
                    });
                    // handleReload(mesDataTableTools);
                  },
                  enable: all == labels[3]),
              TextButtonWithIconBool(
                  label: labels[4],
                  onClick: (a) {
                    setState(() {
                      all = labels[4];
                      simpleFilter = labels[4];
                    });
                    // handleReload(mesDataTableTools);
                  },
                  enable: all == labels[4])
            ],
          )
        ],
        format: (element) {
          return {
            'gp_id': element['id'] ?? '',
            'gp_hours_estimated': element['estimated_time'] ?? '',
            'Solicitante': element['staff']?['fullname'] ?? '',
            'MSDRLS07': element['individual']['asset']['name_asset'] ?? '',
            'gp_priority': element['priority']['name_priority'] ?? '',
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
