import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/checkbox_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';

class SelectMultipleComponent extends StatefulWidget {
  final List<Map> allItems;
  final String label;
  final void Function(bool?)? onChanged;
  const SelectMultipleComponent(
      {super.key, this.onChanged, required this.allItems, required this.label});

  @override
  State<SelectMultipleComponent> createState() =>
      _SelectMultipleComponentState();
}

class _SelectMultipleComponentState extends State<SelectMultipleComponent> {
  final TextEditingController searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return TextButton(
        onPressed: () {
          showDialogComponent(
            context,
            title: Row(
              children: [
                Icon(
                  Icons.list_alt,
                  color: Theme.of(context).colorScheme.primary,
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: TitleComponent(
                    textContent: widget.label,
                    size: 16,
                  ),
                ),
                // TextFieldComponent(label: 'Buscar',onChanged: (a){

                // },controller: searchController,)
              ],
            ),
            content: SizedBox(
              width: 300,
              child: ListView.builder(
                itemCount: widget.allItems.length,
                itemBuilder: (context2, index) {
                  return Row(
                    children: [
                      CheckboxComponent(
                          value: widget.allItems[index]['status'],
                          onChanged: (a) {
                            if (widget.onChanged == null) {
                              closeDialog(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                  snackBarFinalError(
                                      'Este campo esta desabilitado'));
                            } else {
                              widget.onChanged!(a);
                            }
                          }),
                      Flexible(
                        child: TextSingleComponent(
                            textContent: widget.allItems[index]['name']),
                      )
                    ],
                  );
                },
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              // color: Theme.of(context).colorScheme.primary,
              border: Border.all(
                  color: widget.onChanged == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary),
              borderRadius: BorderRadius.circular(100)),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            direction: Axis.horizontal,
            children: [
              Icon(Icons.list_alt,
                  color: widget.onChanged == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: TextSingleComponent(
                  textContent: widget.label,
                  colorString: widget.onChanged == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary,
                ),
              )
            ],
          ),
        ));
  }
}
