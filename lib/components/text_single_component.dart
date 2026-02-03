import 'package:flutter/material.dart';

class TextSingleComponent extends StatelessWidget {
  final String textContent;
  final Color? colorString;
  final FontWeight? fontWeight;
  final TextAlign? textAlign;
  final FontStyle? fontStyle;
  final double? size;
  const TextSingleComponent(
      {super.key,
      this.fontWeight,
      this.textAlign,
      this.fontStyle,
      this.size,
      required this.textContent,
      this.colorString});

  @override
  Widget build(BuildContext context) {
    Color onBackground = Theme.of(context).colorScheme.onBackground;
    return Text(textContent,
        textAlign: textAlign,
        style: TextStyle(
          fontSize: size ?? 14,
          fontWeight: fontWeight,
          fontStyle: fontStyle,
          color: colorString ?? onBackground,
        ));
  }
}
