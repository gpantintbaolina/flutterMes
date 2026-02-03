import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class ResumColumnCustom extends StatelessWidget {
  final String title;
  final String value;
  final Widget? childWidget;

  const ResumColumnCustom(
      {super.key, required this.title, required this.value, this.childWidget});

  @override
  Widget build(BuildContext context) {
    Color secondary = Theme.of(context).colorScheme.secondary;
    return Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        TextSingleComponent(colorString: secondary, textContent: title),
        TextSingleComponent(
          textContent: value,
          fontWeight: FontWeight.w600,
          colorString: secondary,
        ),
      ]),
      childWidget ?? const Text('')
    ]);
  }
}
