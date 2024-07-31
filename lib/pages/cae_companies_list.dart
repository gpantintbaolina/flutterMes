import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:go_router/go_router.dart';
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
        urlGet: 'api/v1/prl/cae/business/list',
        onClick: (element) {
          showDialogComponent(context,
              title: const TitleComponent(
                textContent: 'Editar empresa',
                size: 12,
              ),
              content: Container(
                  child: Wrap(runSpacing: 8, children: [
                const SelectComponent(
                    label: 'Tipo de empresa', items: [], value: null),
                const TextFieldComponent(label: 'Dirección'),
                const TextFieldComponent(label: 'Responsable'),
                const SelectComponent(label: 'Estado', items: [], value: null),
                ButtonElevatorComponent(
                  onPressed: () {},
                  child: 'Enviar',
                  colorString: Theme.of(context).colorScheme.surface,
                )
              ])));
        },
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
            'Empresa contratante': element['base_business']?['name'] ?? '',
            'Estado': element['active'] == 1 ? 'Activo' : 'Inactivo',
            'Acceso': element['status'] == 1 ? 'Sí' : 'No',
            'Acciones': element['prl_cae_business_type_id'] == null
                ? const SizedBox.shrink()
                : ButtonElevatorComponent(
                    child: 'Listar Documentos',
                    colorBg: Theme.of(context).colorScheme.surface,
                    onPressed: () {
                      context.go(
                          '/auth/module/businesses/list/${element['id']}/documents/${element['prl_cae_business_type_id']}');
                    },
                  ),
          };
        },
      );
    });
  }
}
