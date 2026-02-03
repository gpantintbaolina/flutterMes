import 'dart:io';
// import 'dart:typed_data';

// import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_file_downloader/flutter_file_downloader.dart';
// import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

urlDoc({required url, required context}) {
  final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
  return 'https://${user.justTenant}.tenant.$domainDefine$url';
}

downloadFile({required url, required context}) {
  return FileDownloader.downloadFile(
    url: urlDoc(url: url, context: context),
    onProgress: (fileName, progress) {},
    onDownloadCompleted: (path) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalSuccessful('Descarga realizada'));
    },
    onDownloadError: (path) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Error al descargar'));
    },
  );
}

// saveNetworkImage({required url, required context}) async {
//   final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
//   print('https://${user.justTenant}.tenant.$domainDefine$url');
//   try {
//     var response = await Dio().get(
//         'https://${user.justTenant}.tenant.$domainDefine$url',
//         options: Options(responseType: ResponseType.bytes));
//     await ImageGallerySaver.saveImage(Uint8List.fromList(response.data),
//         quality: 60, name: "getAssetsDoc");
//     Navigator.pop(context);
//     snackBarFinalSucessFull(
//         context: context, e: 'Documento descargado correctamente');
//   } catch (e) {
//     snackBarFinalErrorFull(
//         context: context, e: 'Ups, Error al descarga el documento');
//   }
// }

// saveFileImage({required File file, required context}) async {
//   try {
//     final bytes = file.readAsBytesSync();
//     await ImageGallerySaver.saveImage(bytes, quality: 60, name: "getAssetsDoc");
//     Navigator.pop(context);
//     snackBarFinalSucessFull(
//         context: context, e: 'Documento descargado correctamente');
//   } catch (e) {
//     snackBarFinalErrorFull(
//         context: context, e: 'Ups, Error al descarga el documento');
//   }
// }

Future<List<File>> convertLinksToFiles(List<String> links) async {
  List<File> files = [];
  String path = await getLocalPath();

  for (String link in links) {
    // Aquí puedes usar http para descargar el contenido del enlace
    // Suponiendo que ya tienes el contenido descargado como `data`
    // String data = await downloadData(link);

    // Creando un archivo
    File file = File('$path/${link.split('/').last}');
    // Escribir datos en el archivo (aquí deberías usar el contenido real)
    await file.writeAsString('Contenido del archivo'); // Reemplaza con `data`
    files.add(file);
  }
  return files;
}

Future<String> getLocalPath() async {
  final directory = await getApplicationDocumentsDirectory();
  return directory.path;
}
