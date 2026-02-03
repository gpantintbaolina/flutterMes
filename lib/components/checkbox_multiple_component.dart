import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class CheckboxMultipleComponent extends StatelessWidget {
  final bool? remenberToLoopIt;
  final bool value;
  final String textContent;
  final void Function(bool?)? onChanged;
  const CheckboxMultipleComponent(
      {super.key,
      this.remenberToLoopIt,
      required this.textContent,
      required this.value,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      title: TextSingleComponent(textContent: textContent),
      value: value,
      onChanged: onChanged,
    );
  }
}
