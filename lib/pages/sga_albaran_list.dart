import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class SgaAlbaranList extends StatefulWidget {
  const SgaAlbaranList({super.key});

  @override
  State<SgaAlbaranList> createState() => _SgaAlbaranListState();
}

class _SgaAlbaranListState extends State<SgaAlbaranList> {
  bool reloder = false;
  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Albaranes SGA',
      urlGet: 'api/v1/sga/albarans',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [],
      onClick: (element) async {
        await RoutesV2().sgaAlbaranesForm(
          context: context,
          idAlbaran: element['Albaran'],
          articles: element['#products'],
        );
        setState(() {
          reloder = !reloder;
        });
      },
      format: (element) {
        final List products = element?['products'];
        return {
          'gp_id': element?['id'] ?? '',
          'Albaran': element['number'],
          'Proveedor': element?['provider_name'] ?? '',
          'Fecha de recepción': element?['delivery_date'] ?? '',
          'Articulos': products.map((e) => e['name']).join(', '),
          'Estado': 'Pendiente',
          '#products': products,
        };
      },
    );
  }
}
