import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_file_downloader/flutter_file_downloader.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:provider/provider.dart';

downloadFile({required url, required context}) {
  final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
  print('DOWNLOAD https://${user.justTenant}.tenant.$domainDefine$url');
  return FileDownloader.downloadFile(
    url: 'https://${user.justTenant}.tenant.$domainDefine$url',
    onProgress: (fileName, progress) {
      print('aaaaa');
    },
    onDownloadCompleted: (path) {
      print('qlqlq');
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalSuccessful('Descarga realizada'));
    },
    onDownloadError: (path) {
      ScaffoldMessenger.of(context)
          .showSnackBar(snackBarFinalError('Error al descargar'));
    },
  );
}

saveNetworkImage({required url, required context}) async {
  final user = Provider.of<SharedPreferencesProvider>(context, listen: false);
  try {
    var response = await Dio().get(
        'https://${user.justTenant}.tenant.$domainDefine$url',
        options: Options(responseType: ResponseType.bytes));
    await ImageGallerySaver.saveImage(Uint8List.fromList(response.data),
        quality: 60, name: "getAssetsDoc");
    Navigator.pop(context);
    snackBarFinalSucessFull(
        context: context, e: 'Documento descargado correctamente');
  } catch (e) {
    snackBarFinalErrorFull(
        context: context, e: 'Ups, Error al descarga el documento');
  }
}
