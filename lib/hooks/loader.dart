import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/loader_component.dart';

showLoaderComponent(BuildContext context) {
  showDialog(
    barrierDismissible: false,
    context: context,
    builder: (context) {
      return const AlertDialog(
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        content: SizedBox(
            height: 50,
            width: 50,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                LoaderComponent(),
              ],
            )),
      );
    },
  );
}
