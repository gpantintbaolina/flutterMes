import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/select_child_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/final/conditionals.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/components/button_icon_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/item_mes_data_table.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/final/operators.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/date_picker.dart';
import 'package:flutter_application_1/hooks/list_flex.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';
import 'package:flutter_application_1/interfaces_frontend/filter_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/header_interface.dart';
import 'package:flutter_application_1/interfaces_frontend/mes_data_table_item_interface.dart';
import 'package:flutter_application_1/provider/mes_data_table_tools.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';

class MesDataTablePage extends StatefulWidget {
  final String codeTitle;
  final String urlGet;
  final List<Widget>? widgetsAppbar;
  final String? simpleFilter;
  final Function format;
  final Function? onClick;
  final Function? countHandler;
  final bool? select;
  final bool? listAll;
  final bool? countItem;
  final bool? reload;
  final bool? baseApp;
  final bool? showSearch;
  final bool? showReloadButton;
  final bool? loader;
  final bool? resetPage;
  final String? moreFilters;
  final EdgeInsets? padding;
  final Function? selectHandler;
  final List<Widget>? listHeadersWidgets;
  final int? longstring;
  final ColorsCards? coloring;
  final List? updateList;

  /// Si se define, la leyenda de colores (coloringHistory) se vuelve táctil e
  /// invoca este callback al pulsarla (p. ej. abrir un filtro por estado).
  final VoidCallback? onColoringTap;

  /// Se invoca con la lista cruda del API tras cargar (para caché offline).
  final void Function(List<Map>)? onListLoaded;

  /// UI propia para cada registro. `null` = tarjeta por defecto
  /// ([ItemMesDataTable]). Recibe el registro crudo y el formateado, el
  /// color de `coloring` y las acciones de `onClick`, `select` y `countItem`.
  /// No se envuelve en `TextButton`: el tap lo gestiona el propio item con
  /// `item.onTap`. `longstring` no aplica.
  final MesDataTableItemBuilder? itemBuilder;

  /// Si se define, tras cada búsqueda (>= 3 caracteres) se piden búsquedas
  /// parecidas a este endpoint (`?search=`) y se muestran como chips
  /// "¿Quisiste decir?" por si el operario tecleó mal (TOBALINA-1043).
  final String? suggestionsUrl;
  const MesDataTablePage(
      {super.key,
      this.itemBuilder,
      this.suggestionsUrl,
      this.onClick,
      this.onListLoaded,
      this.onColoringTap,
      this.widgetsAppbar,
      this.reload,
      this.simpleFilter,
      this.resetPage,
      this.coloring,
      this.listHeadersWidgets,
      this.moreFilters,
      this.loader,
      this.showReloadButton,
      this.listAll,
      this.longstring,
      this.select,
      this.updateList,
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

  /// Registro crudo de cada mapa formateado de [listCard]. Va asociado al
  /// propio objeto, así sigue bien aunque [listCard] se vacíe o se concatene.
  final Expando<Map> _rawOf = Expando<Map>('rawOf');

  TextEditingController searchController = TextEditingController(text: '');
  ScrollController scrollingController = ScrollController();
  int currentPage = 1;
  int lastPage = 1;
  bool empty = false;
  List<String> searchSuggestions = [];
  String lastSuggestionsSearch = '';
  int _suggestionsSeq = 0;
  List<HeaderInterface> filterAdvancedHeaders = [];
  List<DropdownMenuItem<dynamic>> selectFilterHeaders = [];
  List<DropdownMenuItem<dynamic>> conditionalQuerysMesDataTable = [];
  HeaderInterface? columnSelected;
  PageController pageController = PageController(
    initialPage: 0,
  );
  DateTime selectedDate = DateTime.now();
  List<FilterInterface> listFilters = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
      getList();
    });
  }

  MesDataTableToolsProvider? _toolsProvider;
  bool? _lastToolsReloadFlag;
  bool _silentReloading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider =
        Provider.of<MesDataTableToolsProvider>(context, listen: false);
    if (!identical(provider, _toolsProvider)) {
      _toolsProvider?.removeListener(_onToolsReload);
      _toolsProvider = provider;
      _lastToolsReloadFlag = provider.statusReload;
      _toolsProvider!.addListener(_onToolsReload);
    }
  }

  /// Recarga silenciosa disparada por el provider (p.ej. evento socket
  /// `update_records`). Solo actúa cuando el flag realmente cambia.
  /// No vacía la lista actual: muestra un indicador delgado mientras llegan
  /// los datos nuevos y luego los reemplaza, para evitar el parpadeo en blanco.
  Future<void> _onToolsReload() async {
    if (!mounted) return;
    final current = _toolsProvider?.statusReload;
    if (current == _lastToolsReloadFlag) return;
    _lastToolsReloadFlag = current;
    setState(() {
      currentPage = 1;
      _silentReloading = true;
    });
    await getList(silent: true);
    if (mounted) {
      setState(() {
        _silentReloading = false;
      });
    }
  }

  @override
  void dispose() {
    _toolsProvider?.removeListener(_onToolsReload);
    scrollingController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MesDataTablePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.urlGet != oldWidget.urlGet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          currentPage = 1;
          listCard = [];
        });
        getList();
      });
    }

    if (widget.reload != oldWidget.reload) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          listCard = [];
        });
        getList();
      });
    }

    if (widget.resetPage != oldWidget.resetPage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          currentPage = 1;
        });
      });
    }

    if (widget.moreFilters != oldWidget.moreFilters) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          currentPage = 1;
          listCard = [];
        });
        getList();
      });
    }
    if (widget.updateList != oldWidget.updateList) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          listCard = [];
        });
        formatingData(
            forCurrentPage: 1,
            forLastPage: 1,
            listRaw: widget.updateList ?? [],
            scrolling: true);
      });
    }
    if (widget.simpleFilter != oldWidget.simpleFilter) {
      // La propiedad ha cambiado, puedes realizar acciones aquí
      WidgetsBinding.instance.addPostFrameCallback((_) {
        getList();
      });
    }
  }

  returnList({required dynamic objectRaw}) {
    dynamic mapList = objectRaw;
    while (mapList.runtimeType != List) {
      mapList = objectRaw['data'];
    }
    return mapList;
  }

  formatingData(
      {required List listRaw,
      required bool scrolling,
      required int forCurrentPage,
      required int forLastPage}) {
    final List<Map> format = [];
    final List<HeaderInterface> addAllHeaders = [];

    if (listRaw.isNotEmpty) {
      final findList = returnList(objectRaw: listRaw);
      for (var element in findList) {
        final Map mapFormat = widget.format(element);
        if (element is Map) _rawOf[mapFormat] = element;
        if (mapFormat.keys.toList() is List<HeaderInterface>) {
          addAllHeaders
              .addAll(mapFormat.keys.toList() as List<HeaderInterface>);
        }
        format.add(mapFormat);
      }
    }

    // Acumular headers/filtros en variables locales para un solo setState
    HeaderInterface? newColumnSelected = columnSelected;
    final List<HeaderInterface> newFilterAdvancedHeaders = [];
    final List<DropdownMenuItem<dynamic>> newSelectFilterHeaders = [];
    final alReadyAdded = <String?>[];
    for (final element in addAllHeaders) {
      if (alReadyAdded.contains(element.keyBackEnd)) continue;
      alReadyAdded.add(element.keyBackEnd);
      if (element.keyBackEnd != null) {
        if (newFilterAdvancedHeaders.isEmpty) {
          newColumnSelected = element;
        }
        newFilterAdvancedHeaders.add(element);
        newSelectFilterHeaders.add(
          selectChildComponent(
            context: context,
            value: element,
            textContent: traslate(context: context, code: element.keyFrontEnd),
          ),
        );
      }
    }

    if (mounted) {
      setState(() {
        columnSelected = newColumnSelected;
        filterAdvancedHeaders = newFilterAdvancedHeaders;
        selectFilterHeaders = newSelectFilterHeaders;
        conditionalQuerysMesDataTable = conditionalsQuery
            .map(
              (e) => selectChildComponent(
                  context: context, value: e.key, textContent: e.keyWord),
            )
            .toList();
        listCard = scrolling ? [...listCard, ...format] : format;
        currentPage = widget.listAll == null ? forCurrentPage : 1;
        lastPage = widget.listAll == null ? forLastPage : 1;
      });
    }
  }

  Widget listFilterWidget() {
    return Column(
      children: [
        ...listFilters.map((e) {
          return Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: 150,
                  child: SelectComponent(
                      label: 'Expresión',
                      items: operators.map((e) {
                        return selectChildComponent(
                            context: context,
                            value: e.key,
                            textContent: e.keyWord);
                      }).toList(),
                      onChanged: (p0) {
                        e.setOperatorInterface(p0);
                      },
                      value: null),
                ),
                SizedBox(
                  width: 150,
                  child: SelectComponent(
                      label: 'Columna',
                      items: selectFilterHeaders,
                      onChanged: (p0) {
                        setState(() {
                          e.setHeaderInterface(p0);
                        });
                      },
                      value: null),
                ),

                SizedBox(
                  width: 150,
                  child: SelectComponent(
                      label: 'Condicional',
                      items: conditionalQuerysMesDataTable,
                      onChanged: (p0) {
                        e.setConditionalInterface(p0);
                      },
                      value: null),
                ),
                SizedBox(
                  width: 150,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8.0),
                    child: e.headerInterface.typeValue != null &&
                            e.headerInterface.typeValue == 'date'
                        ? Column(
                            children: [
                              TextSingleComponent(
                                  textContent:
                                      '${e.dateTime.day}/${e.dateTime.month}/${e.dateTime.year}'),
                              ButtonElevatorComponent(
                                onPressed: () async {
                                  final DateTime? date =
                                      await datePickerCustom(context);
                                  if (date != null) {
                                    setState(() {
                                      e.dateTime = date;
                                    });
                                  }
                                },
                                child: 'Seleccionar fecha',
                                colorString:
                                    Theme.of(context).colorScheme.onSecondary,
                              ),
                            ],
                          )
                        : TextFieldComponent(
                            label: 'Buscar', controller: e.value),
                  ),
                ),
                SizedBox(
                    width: 150,
                    child: ButtonIconComponent(
                        color: Theme.of(context).colorScheme.error,
                        icon: Icons.delete,
                        onPressed: () {
                          setState(() {
                            listFilters.remove(e);
                          });
                        })),
                // TextSingleComponent(
                //   textContent: e.value,
                // ),
              ],
            ),
          );
        }),
      ],
    );
  }

  getList({
    scrolling = false,
    bool silent = false,
  }) async {
    try {
      final String filterLog =
          widget.simpleFilter != null && widget.simpleFilter!.isNotEmpty
              ? widget.simpleFilter ?? ''
              : searchController.text;
      final String filters = widget.listAll == null
          ? '${widget.urlGet}?isList=true${widget.moreFilters ?? ''}&search=$filterLog&paginate=10&page=$currentPage'
          : widget.urlGet;
      final response = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: filters,
        // loader: false,
        loader: silent ? false : (widget.loader ?? true),
      );
      final List listRaw = widget.listAll == null
          ? (response['data'] is Map
              ? response['data']['data']
              : response['data'])
          : response['data'];
      if (listRaw.isNotEmpty && widget.onListLoaded != null) {
        widget.onListLoaded!(listRaw.cast<Map>());
      }
      // Paginación de Laravel dentro de `data` ({data: {data, current_page,
      // last_page}}) o en la raíz ({data: [...], current_page, last_page}),
      // como hacen los endpoints con LengthAwarePaginator->toArray().
      final Map? pageMeta = response['data'] is Map
          ? response['data']
          : (response is Map && response['last_page'] != null
              ? response
              : null);
      formatingData(
          listRaw: listRaw,
          scrolling: scrolling,
          forCurrentPage:
              int.tryParse('${pageMeta?['current_page'] ?? 1}') ?? 1,
          forLastPage: int.tryParse('${pageMeta?['last_page'] ?? 1}') ?? 1);
      if (mounted) {
        setState(() {
          empty = listCard.isEmpty ? true : false;
        });
      }
      if (!scrolling) loadSuggestions(filterLog);
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(errorMessage(e)));
      }
    }
  }

  // ─── itemBuilder ────────────────────────────────────────────────────────

  /// Igual que [ItemMesDataTable]: localiza el registro por `gp_id`.
  int _indexOf(Map element) =>
      listCard.indexWhere((e) => e['gp_id'] == element['gp_id']);

  void _toggleSelect(Map element) {
    final i = _indexOf(element);
    if (i < 0) return;
    setState(() => listCard[i]['#select'] = !(listCard[i]['#select'] == true));
    widget.selectHandler?.call(listCard);
  }

  void _changeAmount(Map element, int delta) {
    final i = _indexOf(element);
    if (i < 0) return;
    final current = (listCard[i]['#amount'] as num?) ?? 0;
    final next = current + delta;
    setState(() => listCard[i]['#amount'] = next < 0 ? 0 : next);
    widget.countHandler?.call(listCard);
  }

  Widget _buildCustomItem(BuildContext context, Map element, int index) {
    return widget.itemBuilder!(
      context,
      MesDataTableItemInterface(
        raw: _rawOf[element] ?? element,
        element: element,
        index: index,
        color: ItemMesDataTable.resolveColor(
          context: context,
          element: element,
          bgColor: widget.coloring,
          select: widget.select,
        ),
        onTap: widget.onClick == null ? null : () => widget.onClick!(element),
        selectable: widget.select != null,
        selected: element['#select'] == true,
        toggleSelect:
            widget.select == null ? null : () => _toggleSelect(element),
        countable: widget.countItem != null,
        amount: (element['#amount'] as num?) ?? 0,
        increment:
            widget.countItem == null ? null : () => _changeAmount(element, 1),
        decrement:
            widget.countItem == null ? null : () => _changeAmount(element, -1),
      ),
    );
  }

  // ─── Sugerencias de búsqueda (TOBALINA-1043) ───────────────────────────

  /// Pide búsquedas parecidas sin bloquear la lista; si llega tarde (ya se
  /// buscó otra cosa) se descarta. Un fallo aquí no debe molestar al operario.
  Future<void> loadSuggestions(String search) async {
    if (widget.suggestionsUrl == null) return;
    final term = search.trim();
    final seq = ++_suggestionsSeq;
    if (term.length < 3) {
      if (searchSuggestions.isNotEmpty && mounted) {
        setState(() {
          searchSuggestions = [];
          lastSuggestionsSearch = '';
        });
      }
      return;
    }
    try {
      final response = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            '${widget.suggestionsUrl}?search=${Uri.encodeQueryComponent(term)}',
        loader: false,
      );
      if (!mounted || seq != _suggestionsSeq) return;
      final data = response is Map ? response['data'] : null;
      setState(() {
        searchSuggestions =
            data is List ? data.map((e) => e.toString()).toList() : [];
        lastSuggestionsSearch = term;
      });
    } catch (_) {
      if (mounted && seq == _suggestionsSeq) {
        setState(() => searchSuggestions = []);
      }
    }
  }

  void applySuggestion(String term) {
    setState(() {
      searchSuggestions = [];
      searchController.text = term;
      currentPage = 1;
    });
    getList();
  }

  Widget suggestionsWidget() {
    final color = empty
        ? Colors.orange.shade800
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(Icons.lightbulb_outline, size: 16, color: color),
          Text(
            empty
                ? 'Sin resultados para "$lastSuggestionsSearch". ¿Quisiste decir?'
                : 'Búsquedas parecidas:',
            style: TextStyle(fontSize: 12, color: color),
          ),
          ...searchSuggestions.map((s) => ActionChip(
                avatar: const Icon(Icons.search, size: 14),
                label: Text(s, style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                onPressed: () => applySuggestion(s),
              )),
        ],
      ),
    );
  }

  isHeaderWidgets() {
    return widget.listHeadersWidgets != null &&
        widget.listHeadersWidgets!.isNotEmpty;
  }

  Widget filterAdvanceWidget() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: ButtonIconComponent(
              color: Theme.of(context).colorScheme.primary,
              icon: Icons.filter_alt,
              onPressed: () {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (pageController.hasClients) {
                    // pageController.animateToPage(page index, duration: Duration(milliseconds: 1), curve: Curves.easeInOut);
                    pageController.jumpToPage(1);
                  }
                });
              }),
        ),
      ],
    );
  }

  Widget coloringHistory() {
    // final List<Map<String,Color>> listMaps = [widget.coloring!.colors];
    final keys = widget.coloring!.colors.keys.toList();
    final values = widget.coloring!.colors.values.toList();

    final List<Widget> mapper = List.generate(
      values.length,
      (index) {
        final currentKey = keys.elementAt(index);
        final currentValue = values.elementAt(index);

        return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.center,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: currentValue),
              ),
              TextSingleComponent(
                fontWeight: FontWeight.bold,
                textContent: currentKey,
                textAlign: TextAlign.center,
                // colorString: Theme.of(context).colorScheme.onSecondary,
              ),
            ]);
      },
    );

    final Widget legend = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: widget.onColoringTap != null
          ? [
              ...mapper,
              Icon(Icons.filter_list,
                  size: 18, color: Theme.of(context).colorScheme.primary),
            ]
          : mapper,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: widget.onColoringTap != null
          ? InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: widget.onColoringTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: legend,
              ),
            )
          : legend,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MesDataTableToolsProvider>(
        builder: (context2, mesDataTableTools, child) {
      return Scaffold(
          appBar: widget.baseApp == null
              ? BaseAppBar(
                  goBackBool: true,
                  widgets: [
                    ...?widget.widgetsAppbar,
                    if (widget.showReloadButton == true)
                      IconButton(
                        icon: Icon(Icons.refresh,
                            color: Theme.of(context).colorScheme.onSecondary),
                        tooltip: 'Recargar',
                        onPressed: () {
                          setState(() {
                            currentPage = 1;
                            listCard = [];
                          });
                          getList();
                        },
                      ),
                    widget.showSearch == null
                        ? TextButton(
                            onPressed: () {
                              showDialogComponent(context,
                                  title: const TextSingleComponent(
                                      textContent: 'Buscar'),
                                  content: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                          flex: 4,
                                          child: TextFieldComponent(
                                              controller: searchController,
                                              label: 'MSGNRL13')),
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
                              color: Theme.of(context).colorScheme.surface,
                            ))
                        : const SizedBox.shrink(),
                  ],
                  titleCode: widget.codeTitle)
              : null,
          resizeToAvoidBottomInset: true,
          body: PageView(
            children: [
              Column(
                children: [
                  filterAdvancedHeaders.isNotEmpty
                      ? filterAdvanceWidget()
                      : SizedBox.shrink(),
                  searchController.text.isEmpty
                      ? SizedBox.shrink()
                      : Row(
                          // runAlignment: WrapAlignment.end,
                          // alignment: WrapAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextSingleComponent(textContent: 'Filtrado por:'),
                            TextSingleComponent(
                              textContent: ' ${searchController.text}',
                              fontWeight: FontWeight.bold,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8.0),
                              child: ButtonIconComponent(
                                  color: Theme.of(context).colorScheme.primary,
                                  icon: Icons.clear,
                                  onPressed: () {
                                    setState(() {
                                      searchController.text = '';
                                    });
                                    getList();
                                  }),
                            ),
                            // Padding(
                            //   padding: const EdgeInsets.only(right: 8.0),
                            //   child: ButtonIconComponent(
                            //       color: Theme.of(context).colorScheme.primary,
                            //       icon: Icons.filter_alt,
                            //       onPressed: () {}),
                            // ),
                          ],
                        ),
                  searchSuggestions.isNotEmpty &&
                          searchController.text.trim() == lastSuggestionsSearch
                      ? suggestionsWidget()
                      : const SizedBox.shrink(),
                  ...widget.listHeadersWidgets ?? [],
                  _silentReloading
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 4.0),
                          child: LinearProgressIndicator(minHeight: 2),
                        )
                      : const SizedBox.shrink(),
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
                  widget.coloring != null
                      ? coloringHistory()
                      : SizedBox.shrink(),
                  Expanded(
                    child: Padding(
                        padding: widget.padding ?? const EdgeInsets.all(32),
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
                              if (widget.itemBuilder != null) {
                                return _buildCustomItem(
                                    context, element, index);
                              }
                              final values = element.values.toList();
                              final keys = element.keys.toList();
                              final List<Flex> rowRaw = listFlex(
                                keys: keys,
                                values: values,
                                context: context,
                                longString: widget.longstring,
                              );
                              return Column(
                                children: [
                                  TextButton(
                                      onLongPress: () {},
                                      onPressed: () {
                                        if (widget.onClick != null) {
                                          widget.onClick!(element);
                                        }
                                      },
                                      child: ItemMesDataTable(
                                          bgColor: widget.coloring,
                                          countHandler: widget.countHandler,
                                          countItem: widget.countItem,
                                          select: widget.select,
                                          selectHandler: widget.selectHandler,
                                          setState: setState,
                                          element: element,
                                          listCard: listCard,
                                          rowRaw: rowRaw)),
                                ],
                              );
                            },
                          ),
                        )),
                  ),
                ],
              ),
              // SingleChildScrollView(
              //   child: Padding(
              //     padding: const EdgeInsets.all(32.0),
              //     child: Column(children: [
              //       SelectComponent(
              //           label: 'Columna',
              //           items: selectFilterHeaders,
              //           onChanged: (p0) {
              //             setState(() {
              //               columnSelected = p0;
              //             });
              //             print(columnSelected!.typeValue);
              //           },
              //           value: columnSelected),
              //       Padding(
              //         padding: const EdgeInsets.only(top: 16.0),
              //         child: Row(
              //           children: [
              //             Flexible(
              //               child: SelectComponent(
              //                   label: 'Condicional',
              //                   items: conditionalQuerysMesDataTable,
              //                   onChanged: (p0) {
              //                     print(p0);
              //                   },
              //                   value: null),
              //             ),
              //             Flexible(
              //               child: Padding(
              //                 padding: const EdgeInsets.only(left: 8.0),
              //                 child: columnSelected != null &&
              //                         columnSelected!.typeValue != null &&
              //                         columnSelected!.typeValue == 'date'
              //                     ? Column(
              //                         children: [
              //                           TextSingleComponent(
              //                               textContent:
              //                                   'Fecha de: ${selectedDate.day}/${selectedDate.month}/${selectedDate.year}'),
              //                           ButtonElevatorComponent(
              //                             onPressed: () async {
              //                               final DateTime? date =
              //                                   await datePickerCustom(context);
              //                               if (date != null) {
              //                                 setState(() {
              //                                   selectedDate = date;
              //                                 });
              //                               }
              //                             },
              //                             child: 'Seleccionar fecha',
              //                             colorString: Theme.of(context)
              //                                 .colorScheme
              //                                 .onSecondary,
              //                           ),
              //                         ],
              //                       )
              //                     : TextFieldComponent(label: 'Buscar'),
              //               ),
              //             )
              //           ],
              //         ),
              //       ),
              //       Padding(
              //         padding: const EdgeInsets.only(top: 8.0),
              //         child: SizedBox(
              //           width: MediaQuery.of(context).size.width,
              //           child: Container(
              //             decoration: BoxDecoration(
              //               border: Border.all(
              //                   color: Theme.of(context).colorScheme.primary,
              //                   width:
              //                       1.0), // Cambia el color y el ancho del borde según tus necesidades
              //               borderRadius: BorderRadius.circular(
              //                   16), // Cambia el radio del borde según tus necesidades
              //             ),
              //             child: ButtonIconComponent(
              //                 color: Theme.of(context).colorScheme.primary,
              //                 icon: Icons.plus_one,
              //                 buttonStyle: ButtonStyle(),
              //                 onPressed: () {
              //                   setState(() {
              //                     listFilters.add(FilterInterface(
              //                         headerInterface: columnSelected ??
              //                             filterAdvancedHeaders[0],
              //                         conditionalInterface:
              //                             conditionalsQuery[0],
              //                         operatorInterface: operators[0],
              //                         value: TextEditingController()));
              //                   });
              //                 }),
              //           ),
              //         ),
              //       ),
              //       // listFilterWidget()
              //     ]),
              //   ),
              // ),
            ],
          ));
    });
  }
}
