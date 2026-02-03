import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_type_company_interface.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:flutter_application_1/final/error_message.dart';

class CaeCompaniesList extends StatefulWidget {
  const CaeCompaniesList({super.key});

  @override
  State<CaeCompaniesList> createState() => _CaeCompaniesListState();
}

class _CaeCompaniesListState extends State<CaeCompaniesList> {
  // api/v1/prl/cae/businesses/types
  TextEditingController address = TextEditingController();
  TextEditingController responsible = TextEditingController();
  List<CaeTypeCompany> caeTypeCompany = [];
  List statusComapany = [1, 0];
  int? caeTypeCompanyCurrrent;
  int? caetStatusCompanyCurrent;
  String? nameCompany;
  int? idCompany;
  bool reloader = false;
  handleGetTypeCompanies() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom()
          .getDio(context: context, urlPath: 'api/v1/prl/cae/businesses/types');
      final List data = response['data'];
      setState(() {
        caeTypeCompany = data.map((e) => CaeTypeCompany.fromJson(e)).toList();
      });
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  handleSendEditCompany() async {
    try {
      // ignore: use_build_context_synchronously
      await GetHttpClientCustom().postUrl(
          context: context,
          urlPath: 'api/v1/prl/cae/business/$idCompany',
          jsonData: {
            'name': nameCompany,
            'address': address.text,
            'responsible': responsible.text,
            'id': idCompany,
            'prl_cae_business_type_id': caeTypeCompanyCurrrent,
            'active': caetStatusCompanyCurrent,
            '_method': 'PUT'
          });
      if (mounted) {
        closeDialog(context);
        setState(() {
          reloader = !reloader;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      handleGetTypeCompanies();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return MesDataTablePage(
        codeTitle: 'Empresas',
        urlGet: 'api/v1/prl/cae/business/list',
        reload: reloader,
        onClick: (element) {
          setState(() {
            caeTypeCompanyCurrrent = element['#TipoDeEmpresa'];
            address.text = element['Dirección'] ?? '';
            responsible.text = element['Responsable'] ?? '';
            caetStatusCompanyCurrent = element['Estado'] == 'Activo' ? 1 : 0;
            nameCompany = element['Empresa'];
            idCompany = element['gp_id'];
          });
          showDialogComponent(context,
              title: const TitleComponent(
                textContent: 'Editar empresa',
                size: 12,
              ),
              content: Container(
                  child: Wrap(runSpacing: 8, children: [
                SelectComponent(
                    label: 'Tipo de empresa',
                    onChanged: (a) {
                      setState(() {
                        caeTypeCompanyCurrrent = a;
                      });
                    },
                    items: caeTypeCompany
                        .map((e) => DropdownMenuItem(
                            value: e.id,
                            child: TextSingleComponent(textContent: e.name)))
                        .toList(),
                    value: caeTypeCompanyCurrrent),
                TextFieldComponent(
                  label: 'Dirección',
                  controller: address,
                ),
                TextFieldComponent(
                  label: 'Responsable',
                  controller: responsible,
                ),
                SelectComponent(
                  label: 'Estado',
                  onChanged: (a) {
                    setState(() {
                      caetStatusCompanyCurrent = a;
                    });
                  },
                  items: statusComapany
                      .map((e) => DropdownMenuItem(
                            value: e,
                            child: TextSingleComponent(
                                textContent: e == 1 ? 'Activo' : 'Inactivo'),
                          ))
                      .toList(),
                  value: caetStatusCompanyCurrent,
                ),
                ButtonElevatorComponent(
                  onPressed: handleSendEditCompany,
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
            '#TipoDeEmpresa': element['prl_cae_business_type_id'],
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
