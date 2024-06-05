import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:go_router/go_router.dart';

class GmaoOperationsPage extends StatefulWidget {
  const GmaoOperationsPage({super.key});

  @override
  State<GmaoOperationsPage> createState() => _GmaoOperationsPageState();
}

class _GmaoOperationsPageState extends State<GmaoOperationsPage> {
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Operaciones',
      urlGet: 'api/v1/gmao/order2',
      onClick: (element) {
        context.go('/auth/module/gmao_view_technical/edit/${element['gp_id']}');
      },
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
  }
}
