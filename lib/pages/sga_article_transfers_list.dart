import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class SgaArticleTransfersList extends StatefulWidget {
  const SgaArticleTransfersList({super.key});

  @override
  State<SgaArticleTransfersList> createState() =>
      _SgaArticleTransfersListState();
}

class _SgaArticleTransfersListState extends State<SgaArticleTransfersList> {
  bool reloder = false;

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Transferencias de artículos SGA',
      urlGet: 'api/v1/sga/articles/transfers/list',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [
        // IconButton(
        //   onPressed: () async {
        //     await RoutesV2().sgaOrderPreparationForm(context: context);
        //     setState(() {
        //       reloder = !reloder;
        //     });
        //   },
        //   icon: Icon(
        //     Icons.add,
        //     color: Theme.of(context).colorScheme.onPrimary,
        //   ),
        // ),
        IconButton(
          onPressed: () async {
            await RoutesV2().sgaTransferArticleQr(context: context);
            setState(() {
              reloder = !reloder;
            });
          },
          icon: Icon(
            Icons.qr_code,
            color: Theme.of(context).colorScheme.onPrimary,
          ),
        ),
      ],
      listHeadersWidgets: [],
      onClick: (element) async {
        final text = element?['ID transferencia'] ?? '';
        if (text.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sin texto para copiar')),
          );
          return;
        }
        await Clipboard.setData(ClipboardData(text: text));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Copiado al portapapeles ID transferencia: $text')),
        );
      },
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'ID transferencia': element?['group_uuid'] ?? '',
          'Artículo': element?['article']?['short_desc'] ?? '',
          'Usuario que envió': element?['responsible']?['fullName'] ?? '',
          'Cantidad enviada': element?['quantity'] ?? '',
          'Fecha de envío': element?['transfer_date'] ?? '',
          'Estado': 'En proceso',
        };
      },
    );
  }
}
