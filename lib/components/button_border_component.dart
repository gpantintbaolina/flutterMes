import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class ButtonBorderComponent extends StatelessWidget {
  final String textContent;
  final double? width;
  final void Function()? onPressed;
  final Color? colorText;
  final Color? colorBorder;
  const ButtonBorderComponent(
      {super.key,
      this.width,
      this.colorText,
      this.colorBorder,
      required this.textContent,
      this.onPressed});

  @override
  Widget build(BuildContext context) {
    Color primary = Theme.of(context).colorScheme.primary;
    Color secondary = Theme.of(context).colorScheme.secondary;
    return TextButton(
        onPressed: onPressed,
        child: Container(
            height: 50,
            width: width ?? MediaQuery.of(context).size.width - 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: colorBorder ?? primary),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Icon(Icons.close_rounded, color: primary),
                ),
                TextSingleComponent(
                  textContent: textContent,
                  colorString: colorText ?? secondary,
                ),
              ],
            )));
  }
}
