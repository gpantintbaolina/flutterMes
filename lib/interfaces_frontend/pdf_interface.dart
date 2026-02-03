import 'dart:io';

abstract class PdfRaw {
  late File file;
  late bool toUse;
}

class PdfInterface implements PdfRaw {
  @override
  File file;

  @override
  bool toUse;
  PdfInterface({required this.file, required this.toUse});
}
