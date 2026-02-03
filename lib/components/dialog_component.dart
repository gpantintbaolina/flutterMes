import 'package:flutter/material.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';

Future showDialogComponent(BuildContext context,
    {required Widget content, Widget? title, List<Widget>? actions}) {
  return showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              TextButton(
                  onPressed: () {
                    closeDialog(context);
                  },
                  child: const Icon(Icons.close)),
              title ?? const SizedBox.shrink()
            ],
          ),
          content: content,
          actions: actions,
        );
      });
}
