import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/pages/sga_reception_list_logic.dart';

class SgaReceptionList extends StatefulWidget {
  const SgaReceptionList({super.key});

  @override
  State<SgaReceptionList> createState() => _SgaReceptionListState();
}

class _SgaReceptionListState extends State<SgaReceptionList> {
  bool reloder = false;

  handleRegister(element) async {
    try {
      if (mounted) {
        await RoutesV2().sgaAlbaranesForm(
            context: context,
            idAlbaran: element['id_albaran'].toString(),
            articles: element['lines'] ?? [],
            details: element,
            idForm: element['id']);
      }
      setState(() {
        reloder = !reloder;
      });
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(
            context: context, e: 'Error al obtener los datos: ${e.message}');
      }
    }
  }

  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Recepciones SGA',
      urlGet: 'api/v1/sga/albaran/receptions/list',
      moreFilters: '&exclude_status=processed',
      reload: reloder,
      longstring: 200,
      widgetsAppbar: [
        IconButton(
          icon: const Icon(Icons.call_split, color: Colors.white),
          tooltip: 'Distribuir recepciones',
          onPressed: () =>
              RoutesV2().sgaReceptionDistributionList(context: context),
        ),
      ],
      onClick: (element) async {
        handleRegister(element['#all']);
        // await RoutesV2().sgaReceptions(
        //   context: context,
        //   idForm: element['Albaran'],
        // );
      },
      format: (element) {
        return {
          ...SgaReceptionListLogic.formatElement(element),
          '#all': element,
        };
      },
    );
  }
}
