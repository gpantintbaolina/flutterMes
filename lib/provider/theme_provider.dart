import 'package:flutter/material.dart';

const ColorScheme colorsDefaults = ColorScheme(
  // background: Color(0xFFFFFFFF),
  // onBackground: Color(0xFF333333),
  brightness: Brightness.light,
  secondary: Color.fromARGB(255, 20, 83, 164),
  onSecondary: Color(0xFFFFFFFF),
  error: Color(0xFFD32F2F),
  onError: Color(0xFFFFFFFF),
  surface: Color(0xFFFFFFFF),
  onSurface: Color(0xFF333333),
  primary: Color.fromARGB(255, 12, 106, 182),
  onPrimary: Color(0xFFFFFFFF),
  outline: Colors.grey,
);

class ThemeProvider with ChangeNotifier {
  ThemeData? themeData =
      ThemeData(fontFamily: 'DM Sans', colorScheme: colorsDefaults);

  ThemeProvider(this.themeData);

  getTheme() => themeData;

  setTheme(ThemeData theme) {
    themeData = theme;
    notifyListeners();
  }
}
