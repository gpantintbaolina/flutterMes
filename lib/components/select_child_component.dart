import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

DropdownMenuItem selectChildComponent(
    {required BuildContext context,
    required dynamic value,
    required String textContent,
    Color? colorString}) {
  return DropdownMenuItem(
    value: value,
    onTap: () {},
    child: TextSingleComponent(
      textContent: textContent,
      // ignore: use_build_context_synchronously
      colorString: colorString ?? Theme.of(context).colorScheme.onSurface,
    ),
  ) as DropdownMenuItem<dynamic>;
}
