import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaPickingList extends StatefulWidget {
  const SgaPickingList({super.key});

  @override
  State<SgaPickingList> createState() => _SgaPickingListState();
}

class _SgaPickingListState extends State<SgaPickingList> {
  bool reloder = false;

  handleRegister(idAlbaran) async {
    try {
      final Map<String, dynamic> res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/sga/receptionsv2/$idAlbaran',
      );
      final response = res['data'];

      print(response);
      if (mounted) {
        await RoutesV2().sgaAlbaranesForm(
            context: context,
            idAlbaran: idAlbaran,
            articles: response['products'],
            details: response,
            idForm: response['id']);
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
      urlGet: 'api/v1/sga/receptionsv2',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [],
      onClick: (element) async {
        handleRegister(element['Albaran']);
        // await RoutesV2().sgaReceptions(
        //   context: context,
        //   idForm: element['Albaran'],
        // );
      },
      format: (element) {
        return {
          'gp_id': element?['id'] ?? '',
          'Albaran': element['id_albaran'],
          'Estado': 'Pendiente',
          'Usuario que validó':
              element?['user']?['user'] ?? element?['user']?['fullName'] ?? '',
          'Fecha de recepción': element?['date'] ?? '',
          'Daños de empaque': element?['images_report'] == "[]" ? 'No' : 'Sí',
          'Contenido del albaran validado':
              element?['check_albaran'] == 1 ? 'Si' : 'No',
          'Precio del albarán validado':
              element?['excess_delivery_note'] == 1 ? 'Si' : 'No',
        };
      },
    );
  }
}
