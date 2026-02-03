import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_filled_icon_text_component.dart';
import 'package:flutter_application_1/components/dialog_component.dart';

import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/hooks/pickup_image.dart';

showDialogForComponent(
    {required BuildContext context, required Widget child}) async {
  return await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          content: child,
        );
      });
}

popUpChoiceCameraOrGallery({required BuildContext context}) async {
  return await showDialogComponent(context,
      title: TitleComponent(textContent: ''),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // TitleComponent(
          //     textContent: 'Foto nu'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8.0),
            child: TextSingleComponent(
                textAlign: TextAlign.center,
                textContent:
                    '¿Quieres tomar una foto nueva o seleccionar una de la galería?'),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ButtonFilledIconTextComponent(
                  iconAlignment: IconAlignment.start,
                  color: Theme.of(context).colorScheme.onSecondary,
                  textContent: 'Camara',
                  icon: Icons.camera,
                  onPressed: () async {
                    final cameraFile = await imageCamera();
                    // ignore: use_build_context_synchronously
                    Navigator.pop(context, [cameraFile]);
                  }),
              Padding(
                padding: const EdgeInsets.only(left: 4.0),
                child: ButtonFilledIconTextComponent(
                    iconAlignment: IconAlignment.start,
                    color: Theme.of(context).colorScheme.onSecondary,
                    textContent: 'Galeria',
                    icon: Icons.photo,
                    onPressed: () async {
                      final docs = await docUps() ?? [];
                      // ignore: use_build_context_synchronously
                      Navigator.pop(context, docs);
                    }),
              )
            ],
          )
        ],
      ));
}
