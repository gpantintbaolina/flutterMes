import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class RadioButtonComponent extends StatelessWidget {
  final String textContent;
  final String value;
  final String groupValue;
  final void Function(String?)? onChanged;
  const RadioButtonComponent(
      {super.key,
      required this.textContent,
      required this.value,
      required this.groupValue,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return ListTile(
        title: TextSingleComponent(
          size: 12,
          textContent: textContent,
        ),
        leading: Radio(
          value: value,
          groupValue: groupValue,
          onChanged: onChanged,
          activeColor: Theme.of(context).colorScheme.primary,
        ));
  }
}
