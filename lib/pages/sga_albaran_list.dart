import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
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
      widgetsAppbar: [
        ButtonIconComponent(
            color: Theme.of(context).colorScheme.onSecondary,
            icon: Icons.add,
            onPressed: () async {
              await RoutesV2().sgaReceptions(
                context: context,
              );
              setState(() {
                reloder = !reloder;
              });
            })
      ],
      onClick: (element) async {
        if (element['Estado'] == 'Pendiente') {
          await RoutesV2().sgaAlbaranesForm(
            context: context,
            idAlbaran: element['gp_id'],
            articles: element['#products'],
          );
          setState(() {
            reloder = !reloder;
          });
        } else {
          snackBarFinalErrorFull(
              context: context, e: 'La recepción ya está completada');
          return;
        }
      },
      format: (element) {
        final List products = element?['products'];
        return {
          'gp_id': element?['id'] ?? '',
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
