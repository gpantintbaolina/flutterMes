import 'dart:io';

import 'package:flutter/material.dart';

class SelectProvider extends ChangeNotifier {
  late File pdfAudio;

  get getPdfAudio => pdfAudio;

  setPdfAudio(File pdfFile) {
    pdfAudio = pdfFile;
    notifyListeners();
  }
}
