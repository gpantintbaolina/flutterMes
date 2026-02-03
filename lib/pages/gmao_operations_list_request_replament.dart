import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class GmaoOperationListRequestReplamentPage extends StatefulWidget {
  final int id;
  const GmaoOperationListRequestReplamentPage({super.key, required this.id});

  @override
  State<GmaoOperationListRequestReplamentPage> createState() =>
      _GmaoOperationListRequestReplamentPageState();
}

class _GmaoOperationListRequestReplamentPageState
    extends State<GmaoOperationListRequestReplamentPage> {
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
        codeTitle: 'Solicitudes de recambio',
        listAll: true,
        showSearch: false,
        urlGet: 'api/v1/gmao/spDemand/order/${widget.id}',
        format: (a) {
          return {
            'Recambio': a['spare_part']['name'],
            'Cantidad': a['quantity'],
            'Estado': a['status'] == 0 ? 'Pendiente' : 'Entregado',
            'Retiro de la orden': a['retirement_date']
          };
        });
  }
}
