import 'package:flutter/material.dart';

class LoaderComponent extends StatelessWidget {
  const LoaderComponent({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
        child: const CircularProgressIndicator(
      color: Colors.white,
    ));
  }
}
