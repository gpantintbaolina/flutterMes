import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_button_with_icon_bool.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/provider/tenant_client.dart';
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
  bool reloader = true;
  bool reset = true;

  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return Consumer<TenantClientProvider>(
          builder: (context3, tenantClientProvider, child) {
        return PopScope(
          child: MesDataTablePage(
            codeTitle: 'Órdenes pendientes',
            urlGet: urlGetDynamic,
            simpleFilter: simpleFilter,
            reload: reloader,
            longstring: 500,
            // resetPage: reset,
            coloring: ColorsCards(key: 'gp_state', colors: {
              'En Ejecución': Colors.orange,
              'En Pausa': Colors.purple,
              'Por iniciar': Theme.of(context).colorScheme.primary,
              ...tenantClientProvider.hasToHideComponent(
                      'gmao_operations_list', 'btn_fin_de_jornada')
                  ? {}
                  : {
                      'Fin de Jornada': Colors.green,
                    }
              // 'Completada': Colors.green,
              // 'Pendiente por falta de Recambios': Colors.red,
              // 'Anulada': Colors.redAccent,
              // 'Rechazo Epis': Colors.redAccent,
              // 'Finalizado': Colors.blueGrey,
            }),
            onClick: (element) async {
              await RoutesV2().gmaoViewTechnicalTimers(
                  id: element['gp_id'], context: context);
              setState(() {
                reloader = !reloader;
              });
            },
            listHeadersWidgets: [
              tenantClientProvider.hasToHideComponent(
                      'gmao_operations_list', 'tab_list')
                  ? SizedBox.shrink()
                  : Wrap(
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
                'Fecha de inicio': element['start_date'] ?? '',
                'MSDRLS07':
                    element['individual']?['asset']?['name_asset'] ?? '',
                'gp_hours_estimated': element['estimated_time'] ?? '',
                'Solicitante': element['staff']?['fullname'] ?? '',
                'gp_priority': element['priority']?['name_priority'] ?? '',
                'MSINPUT05': element['description_order'] ?? '',
                'Tipo de mantenimiento':
                    element['type']?['name_maintenancetype'] ?? '',
                'gp_state': element['status']?['name_status'] ?? ''
              };
            },
          ),
        );
      });
    });
  }
}
