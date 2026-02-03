// ignore: depend_on_referenced_packages
import 'package:path/path.dart' as path;
import 'dart:io';

File renameFileGeneral(File file) {
  final String dir = path.dirname(file.path);
  final DateTime now = DateTime.now();
  final int milliseconds = now.millisecondsSinceEpoch;

  final String newPath = path.join(dir, '${milliseconds.toString()}.jpg');
  final renameFile = file.renameSync(newPath);
  return renameFile;
}
