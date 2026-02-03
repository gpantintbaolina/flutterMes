import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class GmaoSpecialOrdersPage extends StatefulWidget {
  const GmaoSpecialOrdersPage({super.key});

  @override
  State<GmaoSpecialOrdersPage> createState() => _GmaoSpecialOrdersPageState();
}

class _GmaoSpecialOrdersPageState extends State<GmaoSpecialOrdersPage> {
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Órdenes especiales',
      urlGet: 'api/v1/gmao/order2/list',
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'gp_type': element?['type']?['name_maintenancetype'] ?? '',
          'gp_state': element?['status']?['name_status'] ?? '',
          'MSDRLS07': element?['individual']?['asset']?['name_asset'] ?? '',
          'gp_hours_estimated': element?['estimated_time'] ?? '',
          'MSINPUT05': element?['description_order'] ?? '',
          'Técnico/Proveedor': element?['executor']?['providers']
                  ?['business_name'] ??
              element?['executor']?['staff']?['fullname'] ??
              '',
          'Solicitante': element?['staff']?['fullname'] ?? '',
          'gp_priority': element?['priority']?['name_priority'] ?? '',
          'gp_type_maintenance_2':
              element?['type']?['name_maintenancetype'] ?? '',
          // 'gp_priority': element['priority']['name_priority'] ?? '',
          'Fecha de inicio estimada': element?['start_date'] ?? '',
          'Fecha de inicio real': element?['start_date'] ?? '',
          'Fecha de finalización real': element?['start_date'] ?? '',
        };
      },
    );
  }
}
