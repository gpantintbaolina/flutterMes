import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/loader_component.dart';

class FutureLoaderComponent extends StatelessWidget {
  final Future<String>? futureData;
  final Widget widgetChild;
  const FutureLoaderComponent(
      {super.key, required this.futureData, required this.widgetChild});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: futureData,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: LoaderComponent());
        } else if (snapshot.connectionState == ConnectionState.done) {
          if (snapshot.hasError) {
            return Text('Error: ${snapshot.error}');
          } else {
            return widgetChild;
          }
        } else {
          return const Text('Error: Desconocido');
        }
      },
    );
  }
}
