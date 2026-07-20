import 'package:flutter/material.dart';

class ButtonIconComponent extends StatelessWidget {
  final Color color;
  final IconData icon;
  final ButtonStyle? buttonStyle;
  final void Function()? onPressed;
  final int? badgeCount;
  const ButtonIconComponent(
      {super.key,
      required this.color,
      this.buttonStyle,
      required this.icon,
      required this.onPressed,
      this.badgeCount});

  @override
  Widget build(BuildContext context) {
    final Widget iconWidget = Icon(
      icon,
      color: color,
    );
    return IconButton(
      onPressed: onPressed,
      style: buttonStyle,
      icon: (badgeCount != null && badgeCount! > 0)
          ? Badge(
              label: Text('$badgeCount'),
              child: iconWidget,
            )
          : iconWidget,
    );
  }
}
