import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/loader_component.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/return_page.dart';
import 'package:flutter_application_1/interfaces_backend/pdf_amount_interface.dart';
import 'package:flutter_application_1/services/pdf.dart';

class PdfAudioForm extends StatefulWidget {
  const PdfAudioForm({super.key});

  @override
  State<PdfAudioForm> createState() => _PdfAudioFormState();
}

class _PdfAudioFormState extends State<PdfAudioForm> {
  late PdfAmountInterface pdfAmount;
  late File fileUp;
  bool loader = true;
  Future upFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null) {
      List<File> newFiles = result.paths.map((path) => File(path!)).toList();
      setState(() {
        fileUp = newFiles[0];
      });
      getData();
    } else {
      if (mounted) {
        returnBack(context);
      }
      // User canceled the picker
    }
  }

  Future getData() async {
    try {
      final data = FormData.fromMap({
        'pdf': await MultipartFile.fromFile(fileUp.path),
      });
      if (mounted) {
        final Response response = await PdfDio(context: context).amount(data);
        setState(() {
          loader = false;
          pdfAmount = PdfAmountInterface(
              amount: response.data['amout'], txt: response.data['data']);
        });
        print('Respuesta del servidor: ${pdfAmount.amount}');
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(snackBarFinalError(e.message ?? ''));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    upFile();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BaseAppBar(goBackBool: true),
      body: loader
          ? const Center(child: LoaderComponent())
          : TextSingleComponent(textContent: 'qlqlqlqlql'),
    );
  }
}
