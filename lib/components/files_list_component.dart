import 'dart:io';

import 'package:flowder_ex/flowder_ex.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/components/loader_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/directoryDownload.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
// import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:flutter_file_downloader/flutter_file_downloader.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

class FilesListDocuments extends StatefulWidget {
  final List<Map> allItems;
  final String label;
  final void Function(String)? sendComment;
  final void Function(bool?)? onChanged;
  const FilesListDocuments(
      {super.key,
      this.onChanged,
      this.sendComment,
      required this.allItems,
      required this.label});

  @override
  State<FilesListDocuments> createState() => _FilesListDocumentsState();
}

class _FilesListDocumentsState extends State<FilesListDocuments> {
  final TextEditingController comment = TextEditingController();

  List<Widget> wrappingWidget(
    SharedPreferencesProvider user,
  ) {
    List<Widget> list = [];
    for (var element in widget.allItems) {
      list.add(SizedBox(
        width: 140,
        // height: 100,
        child: Column(
          // mainAxisAlignment: MainAxisAlignment.center,
          // crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                    onPressed: () async {
                      final pathing = await directorySave(user.justTenant);
                      //                 final   options = DownloaderUtils(
                      //     // progressCallback: (current, total) {
                      //     //     final progress = (current / total) * 100;
                      //     //     print('Downloading: $progress');
                      //     // },
                      //     // file: File('$path/loremipsum.pdf'),
                      //     progress: ProgressImplementation(),
                      //     onDone: () {
                      //         OpenFil.open('$path/loremipsum.pdf');
                      //     },
                      //     deleteOnCancel: true,
                      // );
                      FileDownloader.downloadFile(
                          url:
                              'https://demogmao.tenant.preprod-dynamic.getassets-e.com/tenantdemogmao/app/public/attachments/private/maintenance-order/images/assetseversionoriginalfondotransparente.png');

                      // Flowder.download('https://demogmao.tenant.preprod-dynamic.getassets-e.com/tenantdemogmao/app/public/attachments/private/maintenance-order/images/assetseversionoriginalfondotransparente.png', options);
                      // await FlutterDownloader.enqueue(
                      //   url:
                      //       '',
                      //   savedDir: pathing,
                      // );
                    },
                    child: Icon(Icons.download)),
                // Padding(
                //   padding: const EdgeInsets.symmetric(horizontal: 4.0),
                //   child: ElevatedButton(
                //       onPressed: () {}, child: Icon(Icons.delete)),
                // ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: TextSingleComponent(
                textAlign: TextAlign.center,
                fontStyle: FontStyle.italic,
                textContent: reduceString(element['name']),
              ),
            ),
            Divider()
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
                        ButtonElevatorComponent(
                          child: 'Añadir documentos',
                          colorString: Theme.of(context).colorScheme.background,
                          onPressed: () {},
                        ),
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
