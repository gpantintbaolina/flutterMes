import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/checkbox_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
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
  final Function? countHandler;
  final bool? select;
  final bool? listAll;
  final bool? countItem;
  final bool? baseApp;
  final bool? showSearch;
  final double? padding;
  final Function? selectHandler;
  final List<Widget>? listHeadersWidgets;
  const MesDataTablePage(
      {super.key,
      this.onClick,
      this.listHeadersWidgets,
      this.listAll,
      this.select,
      this.selectHandler,
      this.showSearch,
      this.countItem,
      this.countHandler,
      this.padding,
      this.baseApp,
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
  bool empty = false;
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
      final String filters = widget.listAll == null
          ? '${widget.urlGet}/list?isList=true&search=${searchController.text}&paginate=10&page=$currentPage'
          : widget.urlGet;
      final response = await GetHttpClientCustom().getUrl(
        context: context,
        urlPath: filters,
        // loader: false,
      );
      final listRaw =
          widget.listAll == null ? response['data']['data'] : response['data'];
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
        currentPage =
            widget.listAll == null ? response['data']['current_page'] : 1;
        lastPage = widget.listAll == null ? response['data']['last_page'] : 1;
      });
      setState(() {
        empty = listCard.isEmpty ? true : false;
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
        appBar: widget.baseApp == null
            ? BaseAppBar(
                goBackBool: true,
                widgets: [
                  widget.showSearch == null
                      ? TextButton(
                          onPressed: () {
                            showDialogComponent(context,
                                title:
                                    TextSingleComponent(textContent: 'Buscar'),
                                content: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                        flex: 4,
                                        child: TextFieldComponent(
                                            controller: searchController,
                                            label: traslate(
                                                context: context,
                                                code: 'MSGNRL13'))),
                                    Flexible(
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.only(left: 8.0),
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
                          },
                          child: Icon(
                            Icons.search_outlined,
                            color: Theme.of(context).colorScheme.background,
                          ))
                      : SizedBox.shrink()
                ],
                titleCode: widget.codeTitle)
            : null,
        resizeToAvoidBottomInset: true,
        body: Column(
          children: [
            ...widget.listHeadersWidgets ?? [],
            empty == true
                ? Expanded(
                    child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: TitleComponent(
                      size: 12,
                      colorString: Theme.of(context).colorScheme.primary,
                      textContent:
                          'Este listado no cuenta con ${traslate(context: context, code: widget.codeTitle)}',
                    ),
                  ))
                : const SizedBox.shrink(),
            Expanded(
              child: Padding(
                  padding: EdgeInsets.all(widget.padding ?? 32),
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
                          if (keys[i].toString().contains('#')) {
                          } else {
                            rowRaw.add(Flex(
                              direction: Axis.vertical,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TitleComponent(
                                  size: 16,
                                  textContent:
                                      '${traslate(context: context, code: keys[i])}:',
                                  colorString:
                                      Theme.of(context).colorScheme.background,
                                ),
                                TextSingleComponent(
                                  fontStyle: FontStyle.italic,
                                  textContent: reduceString(
                                      values[i].toString(),
                                      longitudMaxima: 12),
                                  colorString:
                                      Theme.of(context).colorScheme.background,
                                ),
                              ],
                            ));
                          }
                        }
                        return Column(
                          children: [
                            TextButton(
                              onLongPress: () {},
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
                                    color: widget.select == null
                                        ? Theme.of(context).colorScheme.primary
                                        : element['#select'] == false
                                            ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                            : Theme.of(context)
                                                .colorScheme
                                                .onBackground,
                                    borderRadius: BorderRadius.circular(16)),
                                child: Stack(children: [
                                  widget.select == null
                                      ? const SizedBox.shrink()
                                      : Positioned(
                                          bottom: 0,
                                          right: 0,
                                          child: Flex(
                                              direction: Axis.vertical,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                CheckboxComponent(
                                                    value: element['#select'],
                                                    onChanged: (a) {
                                                      final finder =
                                                          listCard.indexWhere(
                                                              (elementx) =>
                                                                  elementx[
                                                                      'gp_id'] ==
                                                                  element[
                                                                      'gp_id']);
                                                      setState(() {
                                                        listCard[finder]
                                                                ['#select'] =
                                                            !listCard[finder]
                                                                ['#select'];
                                                      });
                                                      widget.selectHandler!(
                                                          listCard);
                                                    }),
                                                // TextSingleComponent(
                                                //   fontWeight: FontWeight.bold,

                                                //   textContent: 'Seleccionable',
                                                //   // colorString: Colors.red,
                                                //   colorString: Theme.of(context)
                                                //       .colorScheme
                                                //       .background,
                                                // ),
                                              ]),
                                        ),
                                  Wrap(
                                      // runAlignment: WrapAlignment.end,

                                      spacing: 16,
                                      runSpacing: 16,
                                      children: [
                                        ...rowRaw,
                                        widget.countItem == null
                                            ? const SizedBox.shrink()
                                            : Flex(
                                                direction: Axis.vertical,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.start,
                                                children: [
                                                  TextSingleComponent(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      size: 16,
                                                      colorString:
                                                          Theme.of(context)
                                                              .colorScheme
                                                              .background,
                                                      textContent: 'Contador:'),
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      TextButton(
                                                        onPressed: () {
                                                          final finder = listCard
                                                              .indexWhere((elementx) =>
                                                                  elementx[
                                                                      'gp_id'] ==
                                                                  element[
                                                                      'gp_id']);
                                                          setState(() {
                                                            listCard[finder][
                                                                    '#amount'] =
                                                                listCard[finder]
                                                                        [
                                                                        '#amount'] +
                                                                    1;
                                                          });
                                                          widget.countHandler!(
                                                              listCard);
                                                        },
                                                        child: Icon(
                                                          Icons.add_circle,
                                                          size: 20,
                                                          color:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .onSecondary,
                                                        ),
                                                      ),
                                                      TextSingleComponent(
                                                        fontWeight:
                                                            FontWeight.bold,

                                                        textContent:
                                                            element['#amount']
                                                                .toString(),
                                                        // colorString: Colors.red,
                                                        colorString:
                                                            Theme.of(context)
                                                                .colorScheme
                                                                .background,
                                                      ),
                                                      TextButton(
                                                        onPressed: () {
                                                          final finder = listCard
                                                              .indexWhere((elementx) =>
                                                                  elementx[
                                                                      'gp_id'] ==
                                                                  element[
                                                                      'gp_id']);
                                                          setState(() {
                                                            listCard[finder][
                                                                '#amount'] = listCard[
                                                                            finder]
                                                                        [
                                                                        '#amount'] ==
                                                                    0
                                                                ? 0
                                                                : listCard[finder]
                                                                        [
                                                                        '#amount'] -
                                                                    1;
                                                          });
                                                        },
                                                        child: Icon(
                                                          Icons.remove_circle,
                                                          size: 20,
                                                          color:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .background,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                      ]),
                                ]),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  )),
            ),
          ],
        ));
  }
}
