import 'package:flutter/material.dart';

class CheckboxComponent extends StatelessWidget {
  final bool value;
  final void Function(bool?)? onChanged;
  const CheckboxComponent(
      {super.key, required this.onChanged, required this.value});

  @override
  Widget build(BuildContext context) {
    return Checkbox(
      fillColor: WidgetStateColor.resolveWith(
          (states) => Theme.of(context).colorScheme.primary),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
            width: 1.0, color: Theme.of(context).colorScheme.surface),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}
