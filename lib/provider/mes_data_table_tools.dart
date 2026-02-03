import 'package:flutter/material.dart';

class MesDataTableToolsProvider extends ChangeNotifier {
  BuildContext? buildContext;
  bool reloadBool = false;
  get statusReload => reloadBool;
  get getContext => buildContext;

  void reload(bool status) {
    reloadBool = status;
    notifyListeners();
  }

  void setBuildContext(BuildContext context) {
    buildContext = context;
    notifyListeners();
  }
}
