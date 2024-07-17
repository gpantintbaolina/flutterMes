import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:provider/provider.dart';

class CaeCompaniesList extends StatefulWidget {
  const CaeCompaniesList({super.key});

  @override
  State<CaeCompaniesList> createState() => _CaeCompaniesListState();
}

class _CaeCompaniesListState extends State<CaeCompaniesList> {
  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return MesDataTablePage(
        codeTitle: 'Empresas',
        urlGet: 'api/v1/prl/cae/business',
        onClick: (element) {},
        format: (element) {
          return {
            'gp_id': element['id'],
            'Empresa': element['name'],
            'Dirección': element['address'],
            'Correo': element['email'],
            'Responsable': element['responsible'],
            'NIF': element['nif'],
            'Tipo de empresa':
                element['type'] == null ? '' : element['type']['name'],
            'Empresa contratante': element['base_business']['name'],
            'Estado': element['active'] == 1 ? 'Activo' : 'Inactivo',
            'Acceso': element['status'] == 1 ? 'Sí' : 'No',
          };
        },
      );
    });
  }
}
