import 'dart:ffi';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/interfaces_frontend/header_interface.dart';

Widget switchWiget({values, i, longString, context, colorString}) {
  print(values);
  print(i);
  switch (values[i].runtimeType) {
    case Double:
    case Int:
    case String:
      return TextSingleComponent(
        fontStyle: FontStyle.italic,
        textContent: reduceString(values[i].toString(),
            longitudMaxima: longString ?? 12),
        colorString: colorString ?? Theme.of(context).colorScheme.surface,
      );
    default:
      return values[i] is Widget
          ? values[i]
          : TextSingleComponent(
              fontStyle: FontStyle.italic,
              textContent: reduceString(values[i].toString(),
                  longitudMaxima: longString ?? 12),
              colorString: colorString ?? Theme.of(context).colorScheme.surface,
            );
  }
}

List<Flex> listFlex(
    {required List keys,
    required List values,
    required BuildContext context,
    Color? colorString,
    int? longString}) {
  final List<Flex> rowRaw = [];
  for (var i = 0; i < keys.length; i++) {
    if (keys[i].toString().contains('#')) {
    } else {
      rowRaw.add(Flex(
        direction: Axis.vertical,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleComponent(
            size: 16,
            textContent:
                '${traslate(context: context, code: keys[i] is HeaderInterface ? keys[i].keyFrontEnd : keys[i])}:',
            colorString: colorString ?? Theme.of(context).colorScheme.surface,
          ),
          switchWiget(
              context: context,
              i: i,
              longString: longString,
              values: values,
              colorString: colorString)
        ],
      ));
    }
  }
  return rowRaw;
}
