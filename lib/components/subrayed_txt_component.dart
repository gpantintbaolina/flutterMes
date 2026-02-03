import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/title_single_component.dart';

class SubrayedTxtComponent extends StatelessWidget {
  final Color color;
  final String textContent;
  const SubrayedTxtComponent(
      {super.key, required this.color, required this.textContent});

  @override
  Widget build(BuildContext context) {
    Color secondary = Theme.of(context).colorScheme.secondary;
    return Row(children: [
      Container(
        width: 4,
        height: 20,
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(12)),
      ),
      const Text('  '),
      TitleComponent(
        size: 14,
        textContent: textContent,
        colorString: secondary,
      ),
    ]);
  }
}
