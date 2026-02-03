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

String convertSecondsToHoursAndMinutes(String secondsString) {
  // Convertir el string a un entero
  if (secondsString.isEmpty) {
    return '';
  } else {
    int totalSeconds = int.parse(secondsString);

    // Calcular horas y minutos
    int hours = totalSeconds ~/ 3600; // División entera para obtener horas
    int minutes = (totalSeconds % 3600) ~/ 60; // Obtener minutos restantes

    // Formatear la salida como "horas:minutos"
    return '$hours:$minutes';
  }
}
