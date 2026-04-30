import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/pages/sga_stock_list_logic.dart';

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
      format: (element) => SgaStockListLogic.formatElement(element),
    );
  }
}
