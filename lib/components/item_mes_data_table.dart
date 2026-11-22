import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/checkbox_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';

class ItemMesDataTable extends StatelessWidget {
  final bool? select;
  final Map element;
  final List<Map<dynamic, dynamic>> listCard;
  final List<Flex> rowRaw;
  final bool? countItem;
  final Function? countHandler;
  final Function? selectHandler;
  final Function setState;
  final ColorsCards? bgColor;
  final BoxBorder? border;
  final Color? colorSet;
  const ItemMesDataTable(
      {super.key,
      this.select,
      this.colorSet,
      this.countItem,
      this.countHandler,
      this.bgColor,
      this.selectHandler,
      this.border,
      required this.setState,
      required this.element,
      required this.listCard,
      required this.rowRaw});

  /// Color de fondo de un registro: `colorSet` > `coloring` (si no hay
  /// `select`) > selección. Lo usa también el `itemBuilder` de
  /// `MesDataTablePage` para que la UI personalizada tenga el mismo color.
  static Color resolveColor({
    required BuildContext context,
    required Map element,
    ColorsCards? bgColor,
    bool? select,
    Color? colorSet,
  }) {
    if (colorSet != null) {
      return colorSet;
    }
    if (bgColor != null && select == null) {
      Color colorDymamic = Theme.of(context).colorScheme.primary;
      bgColor.colors.forEach((str, color) {
        if (element[bgColor.key] == str) {
          colorDymamic = color;
        }
      });
      return colorDymamic;
    } else {
      return select == null
          ? Theme.of(context).colorScheme.primary
          : element['#select'] == false
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurface;
    }
  }

  @override
  Widget build(BuildContext context) {
    bgColorDynamic() => resolveColor(
        context: context,
        element: element,
        bgColor: bgColor,
        select: select,
        colorSet: colorSet);

    borderStyle() {
      return border;
    }

    return Container(
      width: MediaQuery.of(context).size.width,
      // margin: const EdgeInsets.symmetric(vertical: 0),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
          color: bgColorDynamic(),
          borderRadius: BorderRadius.circular(16),
          border: borderStyle()),
      child: Column(children: [
        Wrap(
            // runAlignment: WrapAlignment.end,

            spacing: 16,
            runSpacing: 16,
            children: [
              ...rowRaw,
              countItem == null
                  ? const SizedBox.shrink()
                  : Flex(
                      direction: Axis.vertical,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        TextSingleComponent(
                            fontWeight: FontWeight.bold,
                            size: 16,
                            colorString: Theme.of(context).colorScheme.surface,
                            textContent: 'Contador:'),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () {
                                final finder = listCard.indexWhere((elementx) =>
                                    elementx['gp_id'] == element['gp_id']);
                                setState(() {
                                  listCard[finder]['#amount'] =
                                      listCard[finder]['#amount'] + 1;
                                });
                                countHandler!(listCard);
                              },
                              child: Icon(
                                Icons.add_circle,
                                size: 20,
                                color:
                                    Theme.of(context).colorScheme.onSecondary,
                              ),
                            ),
                            TextSingleComponent(
                              fontWeight: FontWeight.bold,

                              textContent: element['#amount'].toString(),
                              // colorString: Colors.red,
                              colorString:
                                  Theme.of(context).colorScheme.surface,
                            ),
                            TextButton(
                              onPressed: () {
                                final finder = listCard.indexWhere((elementx) =>
                                    elementx['gp_id'] == element['gp_id']);
                                setState(() {
                                  listCard[finder]['#amount'] =
                                      listCard[finder]['#amount'] == 0
                                          ? 0
                                          : listCard[finder]['#amount'] - 1;
                                });
                              },
                              child: Icon(
                                Icons.remove_circle,
                                size: 20,
                                color: Theme.of(context).colorScheme.surface,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
              select == null
                  ? const SizedBox.shrink()
                  : Row(
                      // direction: Axis.vertical,
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                          TitleComponent(
                            size: 16,
                            textContent:
                                '${traslate(context: context, code: 'Seleccionar')}:',
                            colorString: Theme.of(context).colorScheme.surface,
                          ),
                          CheckboxComponent(
                              value: element['#select'],
                              onChanged: (a) {
                                final finder = listCard.indexWhere((elementx) =>
                                    elementx['gp_id'] == element['gp_id']);
                                setState(() {
                                  listCard[finder]['#select'] =
                                      !listCard[finder]['#select'];
                                });
                                selectHandler!(listCard);
                              }),
                          // TextSingleComponent(
                          //   fontWeight: FontWeight.bold,

                          //   textContent: 'Seleccionable',
                          //   // colorString: Colors.red,
                          //   colorString: Theme.of(context)
                          //       .colorScheme
                          //       .surface,
                          // ),
                        ]),
            ]),
      ]),
    );
  }
}
