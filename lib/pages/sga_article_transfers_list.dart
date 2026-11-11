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

  /// Traslados crudos cargados, por id, para enseñar sus líneas al pulsar.
  final Map<String, Map<String, dynamic>> _rawById = {};

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Recepción de transferencias de artículos',
      urlGet: 'api/v1/sga/articles/transfers/list',
      // Una fila por traslado (group_uuid), no por artículo.
      moreFilters: SgaArticleTransfersListLogic.groupedFilter,
      onListLoaded: (list) {
        for (final e in list) {
          _rawById['${e['id']}'] = Map<String, dynamic>.from(e);
        }
      },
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
      onClick: (element) => _showTransfer(element),
      format: (element) => SgaArticleTransfersListLogic.formatElement(element),
    );
  }

  Future<void> _copyTransferId(String text) async {
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sin texto para copiar')),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copiado al portapapeles ID transferencia: $text')),
    );
  }

  /// Detalle del traslado: sus líneas y un botón para copiar el ID.
  void _showTransfer(Map element) {
    final id = SgaArticleTransfersListLogic.getTransferId(
        Map<String, dynamic>.from(element));
    final raw = _rawById['${element['gp_id']}'];
    final lines = SgaArticleTransfersListLogic.lines(raw);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text('Traslado (${lines.length} líneas)'),
                subtitle: Text(id.isEmpty ? 'Sin ID de transferencia' : id),
                trailing: IconButton(
                  tooltip: 'Copiar ID',
                  icon: const Icon(Icons.copy),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _copyTransferId(id);
                  },
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: lines.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) => ListTile(
                    dense: true,
                    title: Text('${lines[i]['name'] ?? ''}'),
                    trailing: Text('${lines[i]['quantity'] ?? ''}'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
