import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/provider/theme_provider.dart';

snackBarFinalError(String textContent) {
  return SnackBar(
      content: TextSingleComponent(
          textContent: textContent, colorString: colorsDefaults.background),
      backgroundColor: colorsDefaults.primary);
}

snackBarFinalSuccessful(String textContent) {
  return SnackBar(
      content: TextSingleComponent(
          textContent: textContent,
          fontWeight: FontWeight.bold,
          colorString: colorsDefaults.background),
      backgroundColor: colorsDefaults.primary);
}
