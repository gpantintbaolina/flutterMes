import 'dart:io';

import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

Future<File?> imageCamera() async {
  try {
    final image = await ImagePicker().pickImage(source: ImageSource.camera);
    if (image == null) return null;
    final File imageTemporary = File(image.path);
    return imageTemporary;
    // ignore: empty_catches
  } on String {}
  return null;
}

Future<FormData> multipleFiles(
    {required List<File> images,
    required FormData formData,
    String label = 'file[]'}) async {
  for (var path in images) {
    final file = await MultipartFile.fromFile(path.path);
    formData.files.add(MapEntry(label, file));
  }
  return formData;
}
