import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class SgaStockList extends StatefulWidget {
  const SgaStockList({super.key});

  @override
  State<SgaStockList> createState() => _SgaStockListState();
}

class _SgaStockListState extends State<SgaStockList> {
  bool reloder = false;
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Stock',
      urlGet: 'api/v1/sga/warehouses/stocks/list',
      reload: reloder,
      longstring: 50,
      onClick: (element) async {},
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'Almacén': element?['status']?['name_status'] ?? '',
          'Artículo': element?['article']?['short_desc'] ?? '',
          'Cantidad stock del artículo': element?['warehouse']?['name'] ?? '',
          'Ubicación del artículo en el almacén':
              element?['location_inner']?['name'] ?? '',
          'Lote del artículo': element?['lot'] ?? '',
          'Número de serie del artículo': element?['serial_number'] ?? '',
          'Fecha de ingreso del artículo': element?['entry_date'] ?? '',
          'Fecha de caducidad del artículo': element?['expiration_date'] ?? '',
        };
      },
    );
  }
}
