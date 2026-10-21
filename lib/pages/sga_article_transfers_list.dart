import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/pages/sga_article_transfers_list_logic.dart';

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
      codeTitle: 'Recepción de transferencias de artículos',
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
        final text = SgaArticleTransfersListLogic.getTransferId(element);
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
      format: (element) => SgaArticleTransfersListLogic.formatElement(element),
    );
  }
}
