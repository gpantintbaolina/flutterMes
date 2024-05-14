import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';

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
          showDialog(
              context: context,
              builder: (context) {
                return AlertDialog(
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
                            Checkbox(
                                value: widget.allItems[index]['status'],
                                onChanged: widget.onChanged),
                            TextSingleComponent(
                                textContent: reduceString(
                                    widget.allItems[index]['name'],
                                    longitudMaxima: 25))
                          ],
                        );
                      },
                    ),
                  ),
                );
              });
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
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(Icons.list_alt,
                  color: widget.onChanged == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary),
              Padding(
                padding: const EdgeInsets.only(left: 8.0),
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
