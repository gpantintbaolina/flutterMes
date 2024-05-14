import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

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
            backgroundColor:
                MaterialStateProperty.resolveWith((states) => colorBg)),
        child: TextSingleComponent(
          textContent: child,
          colorString: colorString,
        ),
      ),
    );
  }
}
