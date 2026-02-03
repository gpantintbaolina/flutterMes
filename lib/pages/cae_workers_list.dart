import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_button_with_icon_bool.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class CaeWorkersList extends StatefulWidget {
  const CaeWorkersList({super.key});

  @override
  State<CaeWorkersList> createState() => _CaeWorkersListState();
}

class _CaeWorkersListState extends State<CaeWorkersList> {
  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return MesDataTablePage(
        codeTitle: 'Trabajadores',
        urlGet: 'api/v1/prl/cae/workers/list',
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        listHeadersWidgets: [
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: TextButtonWithIconBool(
              label: 'TC2',
              onClick: (a) {
                context.go('/auth/module/workers/tc2', extra: []);
              },
              enable: true,
              icon: Icons.edit_document,
            ),
          )
        ],
        onClick: (element) {
          context.go('/auth/module/workers/${element['gp_id']}/update');
        },
        format: (element) {
          return {
            'gp_id': element['id'],
            'DNI': element['dni'],
            'Nombre': element['name'],
            'Primer apellido': element['first_last_name'],
            'Segundo apellido': element['second_last_name'],
            'Empresa': element['business']['name'],
            'Lugar de trabajo': element['place']['name'],
            'Puesto de trabajo': element['station']['name'],
            'Fecha de ingreso': element['admission_date'],
            'TC2 aprobado': element['active'] == 1 ? 'Sí' : 'No',
            'Autoónomo': element['autonomous'] == 1 ? 'Sí' : 'No',
            'Estado': element['active'] == 1 ? 'Activo' : 'Inactivo',
            'Acceso': element['status'] == 1 ? 'Sí' : 'No',
          };
        },
      );
    });
  }
}
