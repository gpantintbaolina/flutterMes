import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class ButtonFilledIconTextComponent extends StatelessWidget {
  final IconData icon;
  final String textContent;
  final IconAlignment iconAlignment;
  final Color? color;
  final void Function()? onPressed;
  final ButtonStyle? styles;
  const ButtonFilledIconTextComponent(
      {super.key,
      this.color,
      required this.iconAlignment,
      required this.textContent,
      required this.icon,
      this.styles,
      required this.onPressed});

  @override
  Widget build(BuildContext context) {
    Color onSecondary = color ?? Theme.of(context).colorScheme.onSecondary;
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(
        icon,
        color: onSecondary,
      ),
      iconAlignment: iconAlignment,
      label: TextSingleComponent(
        textContent: textContent,
        colorString: onSecondary,
      ),
      style: styles,
    );
  }
}
