import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';

class CommentsComponent extends StatefulWidget {
  final List<Map> allItems;
  final String label;
  final void Function(String)? sendComment;
  final void Function(bool?)? onChanged;
  const CommentsComponent(
      {super.key,
      this.onChanged,
      this.sendComment,
      required this.allItems,
      required this.label});

  @override
  State<CommentsComponent> createState() => _CommentsComponentState();
}

class _CommentsComponentState extends State<CommentsComponent> {
  final TextEditingController comment = TextEditingController();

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
                        Icons.add_comment,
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
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                            height: 100,
                            child: Row(
                              children: [
                                Expanded(
                                    flex: 6,
                                    child: TextFieldComponent(
                                        controller: comment,
                                        label: 'Añadir Comentario')),
                                Expanded(
                                    child: TextButton(
                                  child: const Icon(Icons.send),
                                  onPressed: () {
                                    widget.sendComment!(comment.text);
                                    comment.text = '';
                                    closeDialog(context);
                                  },
                                ))
                              ],
                            )),
                        Expanded(
                          flex: 6,
                          child: ListView.builder(
                            itemCount: widget.allItems.length,
                            // reverse: true,
                            itemBuilder: (context2, index) {
                              return Column(
                                children: [
                                  TextSingleComponent(
                                    fontStyle: FontStyle.italic,
                                    textContent:
                                        '"${widget.allItems[index]['message']}"',
                                  ),
                                  TextSingleComponent(
                                      fontWeight: FontWeight.bold,
                                      textContent: reduceString(
                                          widget.allItems[index]['username'],
                                          longitudMaxima: 25)),
                                  TextSingleComponent(
                                      textContent: widget.allItems[index]
                                          ['create_at']),
                                  Divider()
                                ],
                              );
                            },
                          ),
                        ),
                      ],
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
              Icon(Icons.add_comment,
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
