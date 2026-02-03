import 'package:flutter/material.dart';

class LoaderComponent extends StatelessWidget {
  final Color? color;
  const LoaderComponent({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Center(
        child: CircularProgressIndicator(
      color: color ?? Colors.white,
    ));
  }
}
