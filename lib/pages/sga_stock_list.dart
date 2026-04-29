import 'package:flutter/material.dart';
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
      urlGet: 'api/v1/sga/location/slots/stock/list',
      moreFilters: '&include_quarantine=true',
      reload: reloder,
      longstring: 50,
      onClick: (element) async {},
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'Almacén': element?['slot']?['warehouse']?['name'] ?? '—',
          'SKU': element?['article']?['sku_code'] ?? '—',
          'Artículo': element?['article']?['short_desc'] ?? '—',
          'Cantidad': element?['quantity'] ?? '',
          'Slot': element?['slot']?['code'] ?? '—',
          'Denominación': element?['slot']?['denominacion'] ?? '—',
          'Dependencia': element?['slot']?['dependency']?['name'] ?? '—',
        };
      },
    );
  }
}
