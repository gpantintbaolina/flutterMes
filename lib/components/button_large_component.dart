import 'package:flutter/material.dart';

class ButttonLargeGradientComponent extends StatelessWidget {
  final String labelText;
  final Function onPressed;
  const ButttonLargeGradientComponent(
      {super.key, required this.labelText, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    Color backgroundColor = Theme.of(context).colorScheme.onSurface;
    Color surfaceColor = Theme.of(context).colorScheme.primary;
    return Container(
      width: MediaQuery.of(context).size.width,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
              colors: [Theme.of(context).colorScheme.primary, surfaceColor],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter)),
      child: TextButton(
        onPressed: () {
          onPressed();
        },
        child: Text(
          labelText,
          style: TextStyle(color: backgroundColor),
        ),
      ),
    );
  }
}
