// import 'dart:js_interop';

import 'package:flutter/material.dart';

Map<String, Color> _adiotionalColors = const {
  'primary_01': Color(0xFF836CBC),
  'primary_02': Color(0xFF3D0E6D),
  'primary_03': Color(0x00cabdff),
  'white': Color(0xFFFFFFFF),
  'gray_01': Color(0xFF929292),
  'gray_02': Color(0xFFC8C8C8),
  'gray_03': Color(0xFFE6E0E9),
  'gray_04': Color(0xFFF9F9F9),
  'bronze': Color(0xFFFAC153)
};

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

Color searchColor(String nameKey) {
  return _adiotionalColors[nameKey] ?? colorsDefaults.primary;
}
