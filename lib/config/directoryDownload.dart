import 'dart:io';

import 'package:path_provider/path_provider.dart';

directorySave(String dir) async {
  final Directory path = await getApplicationDocumentsDirectory();
  String localPath = path.path + Platform.pathSeparator + dir;
  final savedDir = Directory(localPath);
  bool hasExisted = await savedDir.exists();
  if (!hasExisted) {
    savedDir.create();
  }
  // path = localPath;
  return localPath;
}
