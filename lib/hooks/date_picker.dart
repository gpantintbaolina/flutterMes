import 'package:flutter/material.dart';

datePickerCustom(BuildContext context,
    {DateTime? initialDate, bool Function(DateTime)? disabledDates}) async {
  return await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(21000),
      selectableDayPredicate: disabledDates,
      // locale: const Locale('es', 'ES'),
      builder: (context, child) {
        return Theme(
            data: ThemeData.light().copyWith(
              colorScheme: ColorScheme.light(
                  primary: Theme.of(context).colorScheme.primary,
                  surface: Theme.of(context).colorScheme.surface),
            ),
            child: child ?? const Text(''));
      });
}
