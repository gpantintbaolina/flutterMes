import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/pages/sga_entry_out_list_logic.dart';

class SgaEntryOutList extends StatefulWidget {
  const SgaEntryOutList({super.key});

  @override
  State<SgaEntryOutList> createState() => _SgaEntryOutListState();
}

class _SgaEntryOutListState extends State<SgaEntryOutList> {
  bool reloder = false;
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Entradas/Salidas',
      urlGet: 'api/v1/sga/articles/movements/list',
      reload: reloder,
      longstring: 50,
      onClick: (element) async {},
      format: (element) => SgaEntryOutListLogic.formatElement(element),
    );
  }
}
