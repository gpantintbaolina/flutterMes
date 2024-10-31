import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/domain.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_file_downloader/flutter_file_downloader.dart';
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
