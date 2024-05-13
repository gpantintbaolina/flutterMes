import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class MesDataTablePage extends StatefulWidget {
  final String codeTitle;
  final String urlGet;
  final Function format;
  final Function? onClick;
  const MesDataTablePage(
      {super.key,
      this.onClick,
      required this.codeTitle,
      required this.urlGet,
      required this.format});

  @override
  State<MesDataTablePage> createState() => _MesDataTablePageState();
}

class _MesDataTablePageState extends State<MesDataTablePage> {
  List<Map> listCard = [];
  TextEditingController searchController = TextEditingController(text: '');
  ScrollController scrollingController = ScrollController();
  int currentPage = 1;
  int lastPage = 1;
  @override
  void initState() {
    super.initState();
    scrollingController.addListener(() {
      if (scrollingController.position.maxScrollExtent ==
          scrollingController.offset) {
        if (currentPage < lastPage) {
          setState(() {
            currentPage++;
          });
          getList(scrolling: true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
              snackBarFinalError('Todos los registros ya fueron cargados'));
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      getList();
    });
  }

  getList({scrolling = false}) async {
    try {
      // ignore: use_build_context_synchronously
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        urlPath:
            '${widget.urlGet}/list?isList=true&search=${searchController.text}&paginate=10&page=$currentPage',
        // loader: false,
      );
      // print('res ${response['data']}');
      final listRaw = response['data']['data'];
      final List<Map> format = [];

      if (listRaw.isEmpty) {
        // final Map mapFormat = widget.format({});
        // format.add(mapFormat);
      } else {
        for (var element in listRaw) {
          final Map mapFormat = widget.format(element);
          format.add(mapFormat);
        }
      }
      setState(() {
        listCard = scrolling == true ? [...listCard, ...format] : format;
        currentPage = response['data']['current_page'];
        lastPage = response['data']['last_page'];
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
                                        getList();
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
            titleCode: widget.codeTitle),
        resizeToAvoidBottomInset: true,
        body: Padding(
            padding: const EdgeInsets.all(32),
            child: RefreshIndicator(
              onRefresh: () async {
                await getList();
              },
              child: ListView.builder(
                itemCount: listCard.length,
                controller: scrollingController,
                // physics: AlwaysScrollableScrollPhysics(),
                itemBuilder: (context, index) {
                  final Map element = listCard.elementAt(index);
                  final values = element.values.toList();
                  final keys = element.keys.toList();
                  final List<Flex> rowRaw = [];
                  for (var i = 0; i < keys.length; i++) {
                    rowRaw.add(Flex(
                      direction: Axis.vertical,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TitleComponent(
                          size: 16,
                          textContent:
                              '${traslate(context: context, code: keys[i])}:',
                          colorString: Theme.of(context).colorScheme.background,
                        ),
                        TextSingleComponent(
                          fontStyle: FontStyle.italic,
                          textContent: reduceString(values[i].toString(),
                              longitudMaxima: 16),
                          colorString: Theme.of(context).colorScheme.background,
                        ),
                      ],
                    ));
                  }
                  return TextButton(
                    onPressed: () {
                      if (widget.onClick != null) {
                        widget.onClick!(element);
                      }
                    },
                    child: Container(
                      width: MediaQuery.of(context).size.width,
                      // margin: const EdgeInsets.symmetric(vertical: 0),
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(16)),
                      child: Wrap(
                          // runAlignment: WrapAlignment.end,
                          spacing: 16,
                          runSpacing: 16,
                          children: [...rowRaw]),
                    ),
                  );
                },
              ),
            )));
  }
}
