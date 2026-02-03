import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class GmaoRequestAdminList extends StatefulWidget {
  const GmaoRequestAdminList({super.key});

  @override
  State<GmaoRequestAdminList> createState() => _GmaoRequestAdminListState();
}

class _GmaoRequestAdminListState extends State<GmaoRequestAdminList> {
  bool reloder = false;
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Autorización de solicitudes',
      urlGet: 'api/v1/gmao/main2/list',
      reload: reloder,
      longstring: 50,
      onClick: (element) async {
        await RoutesV2().gmaoRequestAdminForm(
            context: context,
            id: element['gp_id'],
            status: element['#status_id']);
        setState(() {
          reloder = !reloder;
        });
      },
      format: (element) {
        print(element?['status_id']);
        return {
          'gp_id': element?['id'] ?? '',
          // 'gp_type': element?['type']?['name_maintenancetype'] ?? '',
          '#status_id': element?['status_id'],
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
