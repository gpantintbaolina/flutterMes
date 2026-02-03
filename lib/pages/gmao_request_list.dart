import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class GmaoRequestList extends StatefulWidget {
  const GmaoRequestList({super.key});

  @override
  State<GmaoRequestList> createState() => _GmaoRequestListState();
}

class _GmaoRequestListState extends State<GmaoRequestList> {
  bool reloder = false;
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Solicitudes de Mantenimiento',
      urlGet: 'api/v1/gmao/main2/list',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [
        ButtonIconComponent(
            color: Theme.of(context).colorScheme.onSecondary,
            icon: Icons.add,
            onPressed: () async {
              await RoutesV2().gmaoRequestsCrud(
                context: context,
                statusText: '',
                idForm: -1,
              );
              setState(() {
                reloder = !reloder;
              });
            })
      ],
      onClick: (element) async {
        await RoutesV2().gmaoRequestsCrud(
            context: context,
            idForm: element['gp_id'],
            statusText: element['gp_state']);
        setState(() {
          reloder = !reloder;
        });
      },
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          // 'gp_type': element?['type']?['name_maintenancetype'] ?? '',
          'gp_state': element?['status']?['name_status'] ?? '',
          'Hora': element?['hour_request'] ?? '',
          'Fecha': element?['date_request'] ?? '',
          'MSDRLS07': element?['individual']?['asset']?['name_asset'] ?? '',
          'Solicitante': element?['staff']?['fullname'] ?? '',
          'gp_priority': element?['priority']?['name_priority'] ?? '',
          'gp_type_maintenance_2':
              element?['maintype']?['name_maintenancetype'] ?? '',
          'Notas': element?['description_request'] ?? '',
          'Motivo': element?['rejection_reason'] ?? ''
          // 'gp_priority': element['priority']['name_priority'] ?? '',
        };
      },
    );
  }
}
