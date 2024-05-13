import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/select_multiple_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/dialog_loader.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class GmaoOperationsEditPage extends StatefulWidget {
  final int id;
  const GmaoOperationsEditPage({super.key, required this.id});

  @override
  State<GmaoOperationsEditPage> createState() => _GmaoOperationsEditPageState();
}

class _GmaoOperationsEditPageState extends State<GmaoOperationsEditPage> {
  // // /api/v1/gmao/order2/213
  late int idAssetInidivual;

  int? valuePriority;
  List<DropdownMenuItem> priority = [];

  int? valueState;
  List<DropdownMenuItem> state = [];
  int? valueReplacement;
  List<Map> replacement = [];

  TextEditingController assetIndividual = TextEditingController();
  TextEditingController location = TextEditingController();
  TextEditingController typeAsset = TextEditingController();
  TextEditingController requestPerson = TextEditingController();
  TextEditingController level = TextEditingController();
  TextEditingController dateRequest = TextEditingController();
  // TextEditingController replacement = TextEditingController();
  TextEditingController notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // getAssets();
      config();
    });
  }

  config() async {
    dialogLoader(context);
    handleGetPriority();
    handleGetStatus();
    await handleGetReplacement();
    await handleRegister();
    if (mounted) {
      closeDialog(context);
    }
  }

  // api/v1/gmao/status/list
  handleGetStatus() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/status/list',
      );
      // print('res ${response['data']}');
      final register = response['data'];
      final List<DropdownMenuItem> listRaw = [];
      for (var element in register) {
        // print('element $element');
        listRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name_status'],
            colorString: Colors.grey,
          ),
        ));
      }
      setState(() {
        state = listRaw;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleRegister() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/order2/${widget.id}',
      );
      // print('res ${response['data']}');
      final register = response['data'];

      final List replacementRaw = register['order_spare_parts'] ?? [];
      final ab = replacement;
      print('register $register $ab');
      for (var element in replacementRaw) {
        final int replacem = replacement.indexWhere(
            (elementx) => elementx['id'] == element["spare_part"]['id']);
        print(replacem);
        if (replacem > 0) {
          setState(() {
            replacement[replacem]['status'] = true;
          });
        }
        // setState(() {
        //   chipsReplacement.add(
        //       {'id': element['id'], 'name': element['spare_part']['name']});
        // });
      }
      setState(() {
        idAssetInidivual = register['individual']['id'];
        assetIndividual.text = register['individual']['asset']['name_asset'];
        requestPerson.text = register?['staff']?['fullname'] ?? '';
        valuePriority = register?['priority_id'];
        // print(register['severity']);
        valueState = register?['status_id'];
        level.text = register?['severity']?['name'] ?? '';
        dateRequest.text = register?['start_date'] ?? '';
        notes.text = register?['observations'] ?? '';
        // valueReplacement?.addAll(listRaw);
        // status = register?['status_id']?['name'] ?? '';
        // assetIndividual.text = register['individual']['asset']['name_asset'];
      });
      await handleLocation();
      await handleTypeAsset();
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleTypeAsset() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/asset2/individual/$idAssetInidivual',
      );
      // print('res ${response['data']}');
      final register = response['data'];
      setState(() {
        typeAsset.text = register;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleLocation() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/individual/location/$idAssetInidivual',
      );
      // print('res ${response['data']}');
      final register = response['data'];
      setState(() {
        location.text = register;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleGetPriority() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/priority/list',
      );
      // print('res ${response['data']}');
      final register = response['data'];
      final List<DropdownMenuItem> listPriorityRaw = [];
      for (var element in register) {
        listPriorityRaw.add(DropdownMenuItem(
          value: element['id'],
          child: TextSingleComponent(
            textContent: element['name_priority'],
            colorString: Colors.grey,
          ),
        ));
      }
      setState(() {
        priority = listPriorityRaw;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  handleGetReplacement() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        loader: false,
        urlPath: 'api/v1/gmao/spareparts',
      );
      // print('res ${response['data']}');
      final register = response['data'];
      final List<Map> listRaw = [];
      for (var element in register) {
        listRaw.add(
            {'id': element['id'], 'name': element['name'], 'status': false});
      }
      setState(() {
        replacement = listRaw;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldGetAssetsComponent(
      widgetList: [
        SelectMultipleComponent(allItems: replacement, label: 'Recambios'),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              enabled: false,
              controller: assetIndividual,
              label: traslate(context: context, code: 'MSGNRL09')),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              enabled: false,
              controller: location,
              label: traslate(context: context, code: 'gp_location')),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              enabled: false,
              controller: typeAsset,
              label: traslate(context: context, code: 'MSDRLS12')),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Flex(
            direction: Axis.horizontal,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: TextFieldComponent(
                      enabled: false,
                      controller: requestPerson,
                      label: traslate(context: context, code: 'Solicitante')),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: SelectComponent(
                      label: 'gp_priority',
                      value: valuePriority,
                      items: priority,
                      onChanged: null),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Flex(
            direction: Axis.horizontal,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: SelectComponent(
                      label: 'gp_state',
                      value: valueState,
                      items: state,
                      onChanged: null),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: TextFieldComponent(
                      enabled: false,
                      controller: level,
                      label: traslate(context: context, code: 'gp_level')),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              enabled: false,
              controller: dateRequest,
              label: traslate(context: context, code: 'gp_request_date')),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextFieldComponent(
              enabled: false,
              controller: notes,
              label: traslate(context: context, code: 'gp_notes')),
        ),
      ],
      goBack: true,
      codeTitle: 'Operaciones',
    );
  }
}
