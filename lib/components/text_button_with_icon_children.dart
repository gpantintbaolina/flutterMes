import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class TextButtonWithIconChildren extends StatelessWidget {
  final String label;
  final void Function()? onClick;
  final IconData icon;
  final double? width;
  final bool? offBorder;
  const TextButtonWithIconChildren(
      {super.key,
      required this.label,
      this.onClick,
      this.width,
      this.offBorder,
      required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          // color: Theme.of(context).colorScheme.primary,
          border: offBorder == null
              ? Border.all(
                  color: onClick == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary)
              : null,
          borderRadius: offBorder == null ? BorderRadius.circular(100) : null),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        direction: Axis.horizontal,
        children: [
          Icon(icon,
              color: onClick == null
                  ? Theme.of(context).colorScheme.outline
                  : Theme.of(context).colorScheme.primary),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: TextSingleComponent(
              textContent: label,
              colorString: onClick == null
                  ? Theme.of(context).colorScheme.outline
                  : Theme.of(context).colorScheme.primary,
            ),
          )
        ],
      ),
    );
  }
}
