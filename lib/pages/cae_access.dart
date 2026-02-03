import 'package:dio/dio.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/autocomplete_component.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/image_user.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_frontend/cae_personal_interface.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class CaeAccessPage extends StatefulWidget {
  const CaeAccessPage({super.key});

  @override
  State<CaeAccessPage> createState() => _CaeAccessPageState();
}

class _CaeAccessPageState extends State<CaeAccessPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController dni = TextEditingController();
  final TextEditingController name = TextEditingController();
  final TextEditingController firstLastName = TextEditingController();
  List<CaeWorker> caeWorkers = [];
  CaeWorker? currrentCaeWorker;
  Map? workerDocuments;
  httpQuestionUsers() async {
    try {
      final respose = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/prl/cae/workers/list?access=1&paginate=100000&uid=access&down_at=true',
      );
      final List res = respose['data']['data'];
      final List<CaeWorker> workers = res.map((e) {
        return CaeWorker.fromJson(e);
      }).toList();
      setState(() {
        caeWorkers = workers;
      });
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  httpStatusWorker() async {
    try {
      final respose = await GetHttpClientCustom().postUrl(
          context: context,
          urlPath: 'api/v1/prl/cae/workers/showAccess',
          jsonData: {
            "dni": dni.text,
            "name": name.text,
            "first_last_name": firstLastName.text
          });
      final List res = respose['data'];
      final List<CaeWorker> workers = res.map((e) {
        return CaeWorker.fromJson(e);
      }).toList();
      if (res.isEmpty) {
        if (mounted) {
          snackBarFinalErrorFull(
              context: context, e: 'Trabajador no encontrado');
        }
      } else {
        if (mounted) {
          final respose2 = await GetHttpClientCustom().getDio(
            context: context,
            urlPath: 'api/v1/prl/cae/workers/documents/${workers.first.id}',
          );
          setState(() {
            currrentCaeWorker = workers.first;
            workerDocuments = respose2;
          });
        }
      }
    } on DioException catch (e) {
      if (mounted) {
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      httpQuestionUsers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      codeTitle: 'Acceso',
      keyForm: _formKey,
      goBack: true,
      widgetList: [
        TextFieldComponent(
          label: 'DNI',
          controller: dni,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: AutoComplementComponent(
            displayStringForOption: (option) {
              final CaeWorker opt = option;

              return '${opt.name} ${opt.firstLastName}';
            },
            onSelected: (a) {
              final CaeWorker opt = a;
              setState(() {
                dni.text = opt.dni;
                name.text = opt.name;
                firstLastName.text = opt.firstLastName;
              });
            },
            optionsBuilder: (textEditingValue) {
              return caeWorkers;
            },
          ),
        ),
        currrentCaeWorker == null
            ? const SizedBox.shrink()
            : Container(
                margin: const EdgeInsets.only(top: 8),
                width: MediaQuery.of(context).size.width,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: workerDocuments!['errors'].toString().isNotEmpty
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.primary),
                child: Column(
                  children: [
                    ImageUserComponent(path: currrentCaeWorker!.photo),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      child: TextSingleComponent(
                          fontWeight: FontWeight.bold,
                          colorString: Theme.of(context).colorScheme.surface,
                          textContent:
                              workerDocuments!['errors'].toString().isNotEmpty
                                  ? 'El trabajador no tiene permitido el acceso'
                                  : 'El trabajador tiene permitido el acceso'),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextSingleComponent(
                            colorString: Theme.of(context).colorScheme.surface,
                            fontWeight: FontWeight.bold,
                            textContent: 'Nombre: '),
                        TextSingleComponent(
                            colorString: Theme.of(context).colorScheme.surface,
                            textContent:
                                '${currrentCaeWorker!.name} ${currrentCaeWorker!.firstLastName}'),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextSingleComponent(
                            colorString: Theme.of(context).colorScheme.surface,
                            fontWeight: FontWeight.bold,
                            textContent: 'DNI: '),
                        TextSingleComponent(
                            colorString: Theme.of(context).colorScheme.surface,
                            textContent: currrentCaeWorker!.dni),
                      ],
                    ),
                  ],
                ),
              ),
        Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: ButtonElevatorComponent(
            onPressed: httpStatusWorker,
            child: 'Buscar',
            colorString: Theme.of(context).colorScheme.surface,
          ),
        ),
      ],
    );
  }
}
