import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';

List<Flex> listFlex(
    {required List keys,
    required values,
    required BuildContext context,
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
            textContent: '${traslate(context: context, code: keys[i])}:',
            colorString: Theme.of(context).colorScheme.background,
          ),
          TextSingleComponent(
            fontStyle: FontStyle.italic,
            textContent: reduceString(values[i].toString(),
                longitudMaxima: longString ?? 12),
            colorString: Theme.of(context).colorScheme.background,
          ),
        ],
      ));
    }
  }
  return rowRaw;
}
