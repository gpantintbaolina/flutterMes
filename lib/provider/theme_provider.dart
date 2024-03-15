import 'package:flutter/material.dart';

const ColorScheme colorsDefaults = ColorScheme(
    background: Colors.white,
    onBackground: Color(0xFF929292),
    brightness: Brightness.light,
    secondary: Colors.black,
    onSecondary: Colors.black26,
    error: Color(0xFFFF0000),
    onError: Colors.white,
    surface: Color(0xFF5C19A0),
    onSurface: Colors.white,
    primary: Color(0xFF5C19A0),
    onPrimary: Colors.white);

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
