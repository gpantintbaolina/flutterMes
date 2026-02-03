import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class TextButtonWithIconBool extends StatelessWidget {
  final String label;
  final void Function(bool a) onClick;
  final bool enable;
  final IconData? icon;
  final double? width;
  const TextButtonWithIconBool(
      {super.key,
      required this.label,
      required this.onClick,
      required this.enable,
      this.width,
      this.icon});

  @override
  Widget build(BuildContext context) {
    return TextButton(
        onPressed: () async {
          onClick(enable);
        },
        child: Container(
          width: width,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              // color: Theme.of(context).colorScheme.primary,
              border: Border.all(
                  color: enable == false
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary),
              borderRadius: BorderRadius.circular(100)),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            direction: Axis.horizontal,
            children: [
              icon != null
                  ? Icon(icon,
                      color: enable == false
                          ? Theme.of(context).colorScheme.outline
                          : Theme.of(context).colorScheme.primary)
                  : const SizedBox.shrink(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: TextSingleComponent(
                  textContent: label,
                  colorString: enable == false
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary,
                ),
              )
            ],
          ),
        ));
  }
}
