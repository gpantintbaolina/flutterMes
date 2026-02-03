import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

Future<File> uint8ListToFileUse(Uint8List uint8list, String fileName) async {
  // Obtener el directorio temporal
  final directory = await getTemporaryDirectory();
  // Crear el archivo
  final file = File('${directory.path}/$fileName');
  // Escribir los bytes en el archivo
  await file.writeAsBytes(uint8list);
  return file;
}

Future<Uint8List> imageToUint8List(ImageProvider imageProvider) async {
  // Completer para obtener el objeto ui.Image
  final Completer<ui.Image> completer = Completer<ui.Image>();
  final ImageStream stream = imageProvider.resolve(ImageConfiguration());
  final ImageStreamListener listener =
      ImageStreamListener((ImageInfo info, bool _) {
    completer.complete(info.image);
  });
  stream.addListener(listener);
  final ui.Image image = await completer.future;

  // Convertir ui.Image a ByteData
  final ByteData? byteData =
      await image.toByteData(format: ui.ImageByteFormat.png);
  final Uint8List imageBytes = byteData!.buffer.asUint8List();

  return imageBytes;
}

Future<File> uint8ListToFile(Uint8List uint8list, String filename) async {
  // Obtener el directorio temporal
  final Directory tempDir = await getTemporaryDirectory();
  final String tempPath = tempDir.path;

  // Crear el archivo
  final File file = File('$tempPath/$filename');

  // Escribir los bytes en el archivo
  await file.writeAsBytes(uint8list);

  return file;
}
