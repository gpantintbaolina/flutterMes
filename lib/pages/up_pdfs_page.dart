import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_large_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';
import 'package:flutter_application_1/interfaces_frontend/pdf_interface.dart';
import 'package:flutter_application_1/services/pdf.dart';

class UpPdfsPage extends StatefulWidget {
  const UpPdfsPage({super.key});

  @override
  State<UpPdfsPage> createState() => _UpPdfsPageState();
}

List cards = [];

class _UpPdfsPageState extends State<UpPdfsPage> {
  List<PdfInterface> files = [];
  int page = 1;

  Future pickPDFS() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null) {
      List<File> newFiles = result.paths.map((path) => File(path!)).toList();
      setState(() {
        for (var el in newFiles) {
          files.add(PdfInterface(file: el, toUse: true));
        }
      });
    } else {
      // User canceled the picker
    }
  }

  Widget switchPage() {
    switch (page) {
      case 2:
        return TextButton(
            onPressed: () {
              setState(() {
                page = 1;
              });
            },
            child: const Text('Ver presupuesto'));
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const TextSingleComponent(
                textAlign: TextAlign.center,
                textContent: 'Hasta un maximo de 3 PDF al mismo tiempo'),
            SizedBox(
              height: MediaQuery.of(context).size.height - 370,
              child: ListView.builder(
                  itemCount: files.length,
                  scrollDirection: Axis.vertical,
                  shrinkWrap: true,
                  itemBuilder: (BuildContext context, int index) {
                    final PdfInterface item = files.elementAt(index);
                    return Container(
                      margin: const EdgeInsets.only(top: 8),
                      child: TextButton(
                        onPressed: () {},
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: CheckboxListTile(
                                  title: TextSingleComponent(
                                      textContent: reduceString(
                                          nameFile(item.file.path),
                                          longitudMaxima: 20)),
                                  activeColor:
                                      Theme.of(context).colorScheme.primary,
                                  value: item.toUse,
                                  onChanged: (pdf) {
                                    setState(() {
                                      item.toUse = !item.toUse;
                                    });
                                  }),
                            )
                          ],
                        ),
                      ),
                    );
                  }),
            ),
            ButttonLargeGradientComponent(
              labelText: 'Cargar PDFS',
              onPressed: pickPDFS,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: ButttonLargeGradientComponent(
                labelText: 'Ver presupuesto',
                onPressed: () {
                  setState(() {
                    pdfAmount();
                    page = 2;
                  });
                },
              ),
            )
          ],
        );
    }
  }

  String nameFile(String namePath) {
    return namePath.split(Platform.pathSeparator).last;
  }

  Future pdfAmount() async {
    FormData formData = FormData();
    List<PdfInterface> fileUps = [
      ...files.where((e) {
        return e.toUse == true;
      })
    ];
    List<File> justFilesUp = [
      ...fileUps.map((e) {
        return e.file;
      })
    ];

    for (File file in justFilesUp) {
      String fileName =
          file.path.split('/').last; // Obtiene el nombre del archivo
      formData.files.add(MapEntry(
        'pdf[]', // La clave para los archivos (puedes cambiarla según tus necesidades)
        await MultipartFile.fromFile(file.path, filename: fileName),
      ));
    }

    try {
      if (mounted) {
        final Response response =
            await PdfDio(context: context).amount(formData);
        print('Respuesta del servidor: ${response.data}');
      }
    } catch (error) {
      print('Error al cargar archivos: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    Color background = Theme.of(context).colorScheme.background;
    return Scaffold(
      appBar: const BaseAppBar(),
      body: Container(
        height: MediaQuery.of(context).size.height,
        width: MediaQuery.of(context).size.width,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(color: background),
        child: switchPage(),
      ),
    );
  }
}
