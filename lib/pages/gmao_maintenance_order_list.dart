import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/select_child_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:provider/provider.dart';

class GmaoMaintenanceOrderList extends StatefulWidget {
  const GmaoMaintenanceOrderList({super.key});

  @override
  State<GmaoMaintenanceOrderList> createState() =>
      _GmaoMaintenanceOrderListState();
}

class _GmaoMaintenanceOrderListState extends State<GmaoMaintenanceOrderList> {
  String urlGetDynamic = 'api/v1/gmao/order2/list';
  String currentStatus = 'all';
  bool reloader = true;

  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return PopScope(
        child: MesDataTablePage(
          codeTitle: 'Órdenes de Mantenimiento',
          urlGet: urlGetDynamic,
          reload: reloader,
          moreFilters: '&status=$currentStatus',
          widgetsAppbar: [
            ButtonIconComponent(
                color: Theme.of(context).colorScheme.onSecondary,
                icon: Icons.add,
                onPressed: () async {
                  await RoutesV2()
                      .gmaoMaintenanceOrdersFormCreate(context: context);
                  // setState(() {
                  //   reloder = !reloder;
                  // });
                })
          ],
          listHeadersWidgets: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: SelectComponent(
                  label: 'Estados de las órdenes',
                  items: [
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Todos',
                        value: 'all'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Por iniciar',
                        value: 'start'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Pendiente de aprobación',
                        value: 'approve_pending'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Completada',
                        value: 'finished'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'En Pausa',
                        value: 'pause'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Fin de Jornada',
                        value: 'end_of_day'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Rechazado',
                        value: 'revoked'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Rechazado por EPIS',
                        value: 'epis_revoked'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'En ejecución',
                        value: 'in_progress'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Anulada',
                        value: 'canceled'),
                    selectChildComponent(
                        context: context,
                        colorString: Theme.of(context).colorScheme.primary,
                        textContent: 'Pendiente por falta de recambios',
                        value: 'pending_spare_parts')
                  ],
                  onChanged: (dynamic) {
                    setState(() {
                      currentStatus = dynamic;
                    });
                    print(currentStatus);
                  },
                  value: currentStatus),
            ),
          ],
          longstring: 50,
          // coloring: ColorsCards(key: 'gp_state', colors: {
          //   'Completada': Colors.green,
          //   'En Ejecución': Colors.purple,
          //   'En Pausa': Colors.purple,
          //   'Fin de Jornada': Colors.purple,
          //   'Pendiente por falta de Recambios': Colors.purple,
          //   'Anulada': Colors.redAccent,
          //   'Rechazo Epis': Colors.redAccent,
          //   'Por iniciar': Colors.blue,
          //   'Finalizado': Colors.blueGrey,
          // }),
          onClick: (element) async {
            await RoutesV2().gmaoMaintenanceOrdersForm(
                id: element['gp_id'], context: context);
            setState(() {
              reloader = !reloader;
            });
          },
          //           format: (element) {
          //   return {
          //     keyId: element['id'] ?? '',
          //     HeaderInterface(
          //       keyFrontEnd: 'Fecha de inicio',
          //       keyBackEnd: 'start_date',
          //       typeValue: 'date',
          //     ): element['start_date'] ?? '',
          //     HeaderInterface(
          //             keyFrontEnd: 'MSDRLS07', keyBackEnd: 'name_asset'):
          //         element['individual']?['asset']?['name_asset'] ?? '',
          //     HeaderInterface(
          //             keyFrontEnd: 'gp_hours_estimated',
          //             keyBackEnd: 'estimated_time'):
          //         element['estimated_time'] ?? '',
          //     HeaderInterface(keyFrontEnd: 'Horas dedicadas'):
          //         convertSecondsToHoursAndMinutes(element['hs']),
          //     HeaderInterface(keyFrontEnd: 'Técnico'):
          //         element['executor']?['staff']?['fullname'] ?? '',
          //     HeaderInterface(keyFrontEnd: 'Hora de fin'):
          //         element['date_end_time']?.toString().split(' ')[1] ?? '',
          //     HeaderInterface(keyFrontEnd: 'Solicitante'):
          //         element['staff']?['fullname'] ?? '',
          //     HeaderInterface(keyFrontEnd: 'gp_priority'):
          //         element['priority']?['name_priority'] ?? '',
          //     HeaderInterface(keyFrontEnd: 'MSINPUT05'):
          //         element['description_order'] ?? '',
          //     HeaderInterface(keyFrontEnd: 'Tipo de mantenimiento'):
          //         element['type']?['name_maintenancetype'] ?? '',
          //     HeaderInterface(keyFrontEnd: 'Comentarios'):
          //         element['comments'] ?? '',
          //     HeaderInterface(keyFrontEnd: 'gp_state'):
          //         element['status']?['name_status'] ?? '',
          //   };
          // },
          format: (element) {
            return {
              'gp_id': element['id'] ?? '',
              'Fecha de inicio': element['start_date'] ?? '',
              'MSDRLS07': element['individual']?['asset']?['name_asset'] ?? '',
              'gp_hours_estimated': element['estimated_time'] ?? '',
              'Horas dedicadas': convertSecondsToHoursAndMinutes(element['hs']),
              'Técnico': element['executor']?['staff']?['fullname'] ?? '',
              'Hora de fin':
                  element['date_end_time']?.toString().split(' ')[1] ?? '',
              'Solicitante': element['staff']?['fullname'] ?? '',
              'gp_priority': element['priority']?['name_priority'] ?? '',
              'MSINPUT05': element['description_order'] ?? '',
              'Tipo de mantenimiento':
                  element['type']?['name_maintenancetype'] ?? '',
              'Comentarios': element['comments'] ?? '',
              'gp_state': element['status']?['name_status'] ?? '',
            };
          },
        ),
      );
    });
  }
}
