import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/interfaces_frontend/category_interface.dart';

final List<CategoryInterface> categoriesFinal = [
  CategoryInterface(
      id: 1,
      icon: Icons.picture_as_pdf_outlined,
      name: 'PDF a audio',
      keyName: 'pdfAudio',
      redirectList: '/form/pdfAudio',
      onClickList: () async {
        FilePickerResult? result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        );

        if (result != null) {
          List<File> newFiles =
              result.paths.map((path) => File(path!)).toList();
          return newFiles[0];
        } else {
          // User canceled the picker
        }
      })
];
