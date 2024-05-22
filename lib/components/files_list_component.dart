import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/close_dialog.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
// import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_file_downloader/flutter_file_downloader.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

class FilesListDocuments extends StatefulWidget {
  final List<Map> allItems;
  final String label;
  final void Function(String)? sendComment;
  final void Function(bool?)? onChanged;
  final void Function(File?)? upImageFromCamera;
  const FilesListDocuments(
      {super.key,
      this.onChanged,
      this.sendComment,
      required this.upImageFromCamera,
      required this.allItems,
      required this.label});

  @override
  State<FilesListDocuments> createState() => _FilesListDocumentsState();
}

class _FilesListDocumentsState extends State<FilesListDocuments> {
  final TextEditingController comment = TextEditingController();
  List<File> images = [];

  Future<File?> imageCamera() async {
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.camera);
      if (image == null) return null;
      final File imageTemporary = File(image.path);
      return imageTemporary;
      // userProv.updatePhoto(imageTemporary);

      // final List<MultipartFile> imageFiles = images.map((file) {
      //   return MultipartFile.fromFileSync(file.path);
      // }).toList();
      // ignore: empty_catches
    } on String {}
    return null;
  }

  List<Widget> wrappingWidget(
    SharedPreferencesProvider user,
  ) {
    List<Widget> list = [];
    for (var element in widget.allItems) {
      list.add(SizedBox(
        width: 140,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                    onPressed: () async {
                      FileDownloader.downloadFile(
                        url:
                            'https://${user.justTenant}.tenant.$domainDefine${element['url']}',
                        onDownloadCompleted: (path) {
                          closeDialog(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                              snackBarFinalSuccessful('Descarga realizada'));
                        },
                        onDownloadError: (path) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              snackBarFinalError('Error al descargar'));
                        },
                      );
                    },
                    child: const Icon(Icons.download)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: TextSingleComponent(
                textAlign: TextAlign.center,
                fontStyle: FontStyle.italic,
                textContent: reduceString(element['name'], longitudMaxima: 50),
              ),
            ),
          ],
        ),
      ));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SharedPreferencesProvider>(
        builder: (context2, user, child) {
      return TextButton(
          onPressed: () {
            showDialog(
                context: context,
                builder: (context) {
                  return AlertDialog(
                    title: Row(
                      children: [
                        Icon(
                          Icons.file_copy,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 8.0),
                          child: TitleComponent(
                            textContent: widget.label,
                            size: 16,
                          ),
                        ),
                        // TextFieldComponent(label: 'Buscar',onChanged: (a){

                        // },controller: searchController,)
                      ],
                    ),
                    content: Wrap(
                      children: [
                        ...wrappingWidget(user),
                        // ButtonElevatorComponent(
                        //   child: 'Añadir documentos',
                        //   colorString: Theme.of(context).colorScheme.background,
                        //   onPressed: () {},
                        // ),
                        // ButtonElevatorComponent(
                        //   child: 'Tomar una foto',
                        //   colorString: Theme.of(context).colorScheme.background,
                        //   onPressed: () async {
                        //     final File? imageFromCamera = await imageCamera();
                        //     if (imageFromCamera != null) {
                        //       widget.upImageFromCamera!(imageFromCamera);
                        //     }
                        //   },
                        // ),
                      ],
                    ),
                  );
                });
          },
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                // color: Theme.of(context).colorScheme.primary,
                border: Border.all(
                    color: widget.onChanged == null
                        ? Theme.of(context).colorScheme.outline
                        : Theme.of(context).colorScheme.primary),
                borderRadius: BorderRadius.circular(100)),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              direction: Axis.horizontal,
              children: [
                Icon(Icons.file_copy,
                    color: widget.onChanged == null
                        ? Theme.of(context).colorScheme.outline
                        : Theme.of(context).colorScheme.primary),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: TextSingleComponent(
                    textContent: widget.label,
                    colorString: widget.onChanged == null
                        ? Theme.of(context).colorScheme.outline
                        : Theme.of(context).colorScheme.primary,
                  ),
                )
              ],
            ),
          ));
    });
  }
}
