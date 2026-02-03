import 'package:flutter/material.dart';

class TitleComponent extends StatelessWidget {
  final String textContent;
  final Color? colorString;
  final double? size;
  final TextAlign? textAlign;
  final FontWeight? fontWeight;
  final TextDecoration? textDecoration;
  const TitleComponent(
      {super.key,
      this.size,
      this.textDecoration,
      this.textAlign,
      this.colorString,
      this.fontWeight,
      required this.textContent});

  @override
  Widget build(BuildContext context) {
    return Text(
      textContent,
      textAlign: textAlign,
      style: TextStyle(
          fontSize: size ?? 32,
          fontWeight: fontWeight ?? FontWeight.w700,
          // letterSpacing: -1,
          decoration: textDecoration,
          color: colorString),
    );
  }
}
