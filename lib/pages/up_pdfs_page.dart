import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_border_component.dart';
import 'package:flutter_application_1/components/button_large_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/config/colors_compoents.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';

class UpPdfsPage extends StatefulWidget {
  const UpPdfsPage({super.key});

  @override
  State<UpPdfsPage> createState() => _UpPdfsPageState();
}

List cards = [];

class _UpPdfsPageState extends State<UpPdfsPage> {
  List<File> files = [];
  List filesSelected = [];
  Future pickPDFS() async {
    // return ExtStorage.getExternalStoragePublicDirectory(
    //     ExtStorage.DIRECTORY_DOWNLOADS);
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null) {
      List<File> newFiles = result.paths.map((path) => File(path!)).toList();
      setState(() {
        files = newFiles;
      });
      print('files $files');
    } else {
      // User canceled the picker
    }
  }

  String nameFile(String namePath) {
    return namePath.split(Platform.pathSeparator).last;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseAppBar(),
      body: Container(
        height: MediaQuery.of(context).size.height,
        width: MediaQuery.of(context).size.width,
        padding: const EdgeInsets.all(40),
        decoration: const BoxDecoration(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            ButttonLargeGradientComponent(
              labelText: 'Cargar PDFS',
              onPressed: pickPDFS,
            ),
            // ButtonBorderComponent(
            //   textContent: reduceString(
            //       'qldsahkldsadlñashdjñahdñasdhsakdaskdslhdsahdahdklsalkdhljsadq',
            //       longitudMaxima: 25),
            // ),

            ListView.builder(
                itemCount: files.length,
                scrollDirection: Axis.vertical,
                shrinkWrap: true,
                itemBuilder: (BuildContext context, int index) {
                  final File item = files.elementAt(index);
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    child: TextButton(
                      onPressed: () {
                        print('fileee $item');
                        // widget.handleScreen(item);
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Row(
                            children: [
                              // SvgCustom(
                              //     routeSvg:
                              //         'images/credit_cart_visa.svg',
                              //     semanticsLabel: 'credit_card'),
                              Padding(
                                padding: EdgeInsets.only(left: 16.0),
                                child: TextSingleComponent(
                                    size: 12,
                                    colorString: Colors.black,
                                    fontWeight: FontWeight.w900,
                                    textContent: '**** **** **** 6754'),
                              ),
                            ],
                          ),
                          Radio(
                              activeColor: colorsDefaults.primary,
                              value: item,
                              groupValue: filesSelected,
                              onChanged: (a) {
                                print('aaa $a');
                                setState(() {
                                  filesSelected = [];
                                });
                              })
                        ],
                      ),
                    ),
                  );
                })
          ],
        ),
      ),
    );
  }
}
