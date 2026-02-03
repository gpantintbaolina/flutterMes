import 'package:flutter/material.dart';

class ButtonIconComponent extends StatelessWidget {
  final Color color;
  final IconData icon;
  final ButtonStyle? buttonStyle;
  final void Function()? onPressed;
  const ButtonIconComponent(
      {super.key,
      required this.color,
      this.buttonStyle,
      required this.icon,
      required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      style: buttonStyle,
      icon: Icon(
        icon,
        color: color,
      ),
    );
  }
}
