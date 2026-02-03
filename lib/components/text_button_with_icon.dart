import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_button_with_icon_children.dart';

class TextButtonWithIcon extends StatelessWidget {
  final String label;
  final void Function()? onClick;
  final IconData icon;
  final double? width;
  const TextButtonWithIcon(
      {super.key,
      required this.label,
      this.onClick,
      this.width,
      required this.icon});

  @override
  Widget build(BuildContext context) {
    return TextButton(
        onPressed: () async {
          onClick!();
        },
        child: TextButtonWithIconChildren(
          label: label,
          icon: icon,
          onClick: onClick,
          width: width,
        ));
  }
}
