import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/mes_data_table.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class GmaoAsset2ListPage extends StatefulWidget {
  const GmaoAsset2ListPage({super.key});

  @override
  State<GmaoAsset2ListPage> createState() => _GmaoAsset2ListPageState();
}

class _GmaoAsset2ListPageState extends State<GmaoAsset2ListPage> {
  List<Map> assets = [];
  TextEditingController searchController = TextEditingController(text: '');
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      getAssets();
    });
  }

  getAssets() async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        urlPath:
            'api/v1/gmao/asset2/individualList?isList=true&search=${searchController.text}&paginate=10',
        // loader: false,
      );
      final listRaw = response['data']['data'];
      final List<Map> format = [];
      if (listRaw.isEmpty) {
        format.add({
          'gp_id': '',
          'MSINPUT03': '',
          'MSINPUT20': '',
          'MSINPUT05': '',
        });
      } else {
        for (var element in listRaw) {
          format.add({
            'gp_id': element['id'],
            'MSINPUT03': element['asset']['name_asset'],
            'MSINPUT20': element['codeCompany'] ?? '',
            'MSINPUT05': element['asset']['descrption_asset'] ?? '',
          });
        }
      }
      setState(() {
        assets = format;
      });
    } on String catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: BaseAppBar(
            goBackBool: true,
            widgets: [
              TextButton(
                  onPressed: () {
                    showDialog(
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                              content: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                  flex: 4,
                                  child: TextFieldComponent(
                                      controller: searchController,
                                      label: traslate(
                                          context: context, code: 'MSGNRL13'))),
                              Flexible(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 8.0),
                                  child: TextButton(
                                      onPressed: () {
                                        closeDialog(context);
                                        getAssets();
                                      },
                                      child: Icon(
                                        Icons.search_outlined,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      )),
                                ),
                              )
                            ],
                          ));
                        });
                  },
                  child: Icon(
                    Icons.search_outlined,
                    color: Theme.of(context).colorScheme.background,
                  ))
            ],
            titleCode: 'gp_list_asset_individual'),
        resizeToAvoidBottomInset: true,
        body: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Expanded(child: MesDataTableComponent(info: assets)),
              Container(
                width: 300,
                height: 300,
                child:
                    Flex(direction: Axis.horizontal, children: [Text('qlq')]),
              )
            ],
          ),
        ));
  }
}
