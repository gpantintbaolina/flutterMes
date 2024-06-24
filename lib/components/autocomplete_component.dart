import 'dart:async';

import 'package:flutter/material.dart';

class AutoComplementComponent extends StatelessWidget {
  final void Function(Object)? onSelected;
  final String Function(Object) displayStringForOption;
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
