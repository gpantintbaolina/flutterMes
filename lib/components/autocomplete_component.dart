import 'dart:async';

import 'package:flutter/material.dart';
// import 'package:flutter_application_1/components/text_field_component.dart';

class AutoComplementComponent extends StatelessWidget {
  final void Function(dynamic)? onSelected;
  final String Function(dynamic) displayStringForOption;
  final FutureOr<Iterable<Object>> Function(TextEditingValue) optionsBuilder;
  const AutoComplementComponent(
      {super.key,
      required this.onSelected,
      required this.displayStringForOption,
      required this.optionsBuilder});

  @override
  Widget build(BuildContext context) {
    return Autocomplete(
      // fieldViewBuilder: (context,
      //     textEditingController,
      //     focusNode,
      //     onFieldSubmitted) {
      //   return const TextFieldComponent(
      //       label: 'MSGNRL09');
      // },
      displayStringForOption: displayStringForOption,
      onSelected: onSelected,
      optionsBuilder: optionsBuilder,
    );
  }
}
