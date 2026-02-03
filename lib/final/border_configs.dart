import 'package:flutter/material.dart';

// ignore: prefer_function_declarations_over_variables
final borderSetDefault = ({required BuildContext context}) {
  return Border.all(
    color: Theme.of(context).colorScheme.primary,
    width: 1,
    style: BorderStyle.solid,
  );
};
