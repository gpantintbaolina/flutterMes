import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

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
      widgetsAppbar: [],
      onClick: (element) async {
        handleRegister(element['#all']);
        // await RoutesV2().sgaReceptions(
        //   context: context,
        //   idForm: element['Albaran'],
        // );
      },
      format: (element) {
        final dictionaryStatus = {
          'pending': 'Pendiente',
          'partial': 'Parcial',
          'processed': 'Procesado',
        };

        return {
          'gp_id': element?['id'] ?? '',
          'Albaran': element['id_albaran'],
          'Estado': dictionaryStatus[element?['status']] ?? '',
          'Daños de empaque': element?['images_report'] == "[]" ? 'No' : 'Sí',
          'Artículos': element['lines'] != null
              ? (element['lines'] as List)
                  .map((line) =>
                      '- ${line['short_desc']} (Cantidad: ${line['quantity_validated']})')
                  .join('\n') // <--- Cambio aquí
              : 'Sin artículos',
          '#all': element
        };
      },
    );
  }
}
