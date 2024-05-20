import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class TextButtonWithIcon extends StatelessWidget {
  final String label;
  final void Function()? onClick;
  final IconData icon;
  const TextButtonWithIcon(
      {super.key, required this.label, this.onClick, required this.icon});

  @override
  Widget build(BuildContext context) {
    return TextButton(
        onPressed: () async {
          onClick!();
        },
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              // color: Theme.of(context).colorScheme.primary,
              border: Border.all(
                  color: onClick == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary),
              borderRadius: BorderRadius.circular(100)),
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
        ));
  }
}
