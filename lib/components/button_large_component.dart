import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/colors_compoents.dart';

class ButttonLargeGradientComponent extends StatelessWidget {
  final String labelText;
  final Function onPressed;
  const ButttonLargeGradientComponent(
      {super.key, required this.labelText, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(colors: [
            Theme.of(context).colorScheme.primary,
            colorsDefaults.surface
          ], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
      child: TextButton(
        onPressed: () {
          onPressed();
        },
        child: Text(
          labelText,
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}
