import 'package:flutter/material.dart';

datePickerCustom(BuildContext context, {DateTime? initialDate}) async {
  return await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(21000),
      builder: (context, child) {
        return Theme(
            data: ThemeData.light().copyWith(
              colorScheme: ColorScheme.light(
                  primary: Theme.of(context).colorScheme.primary,
                  surface: Theme.of(context).colorScheme.onBackground),
            ),
            child: child ?? const Text(''));
      });
}
