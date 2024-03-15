import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/text_single_component.dart';

class PdfAudioForm extends StatefulWidget {
  const PdfAudioForm({super.key});

  @override
  State<PdfAudioForm> createState() => _PdfAudioFormState();
}

class _PdfAudioFormState extends State<PdfAudioForm> {
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: BaseAppBar(goBackBool: true),
      body: TextSingleComponent(textContent: 'qlqlq'),
    );
  }
}
