import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';

class ButtonElevatorComponent extends StatelessWidget {
  final String child;
  final void Function()? onPressed;
  final Color? colorBg;
  final Color? colorString;
  const ButtonElevatorComponent(
      {super.key,
      this.colorBg,
      this.colorString,
      required this.onPressed,
      required this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: MediaQuery.of(context).size.width,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith(
                (states) => colorBg ?? Theme.of(context).colorScheme.primary)),
        child: TextSingleComponent(
          textContent: traslate(context: context, code: child),
          colorString: colorString,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
