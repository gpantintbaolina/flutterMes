import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/colors_compoents.dart';

AppBar appBar = AppBar();
Color backgroundColor = colorsDefaults.primary;

class BaseAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Text? title;
  final List<Widget>? widgets;

  /// you can add more fields that meet your needs

  const BaseAppBar({Key? key, this.title, this.widgets}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: title ?? const Text(''),
      backgroundColor: backgroundColor,
      actions: widgets,
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(appBar.preferredSize.height);
}
