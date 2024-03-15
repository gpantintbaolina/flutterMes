import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/colors_compoents.dart';
import 'package:flutter_application_1/provider/history_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

AppBar appBar = AppBar();
Color backgroundColor = colorsDefaults.primary;

class BaseAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Text? title;
  // final Widget childWidget;
  final List<Widget>? widgets;
  final bool? goBackBool;

  /// you can add more fields that meet your needs

  const BaseAppBar({Key? key, this.title, this.widgets, this.goBackBool})
      : super(key: key);

  Widget? goBack(HistoryLogProvider value2, BuildContext context) {
    if (goBackBool != null && goBackBool == true) {
      return TextButton(
          onPressed: () {
            value2.removeOve();
            value2.removeOve();
            context.go(value2.lastPush);
            // returnPage(context);
            // returnPage(context);
            // final String route = getCurrentHistory(context);
          },
          child: Icon(
            Icons.arrow_back,
            color: colorsDefaults.background,
          ));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<HistoryLogProvider>(builder: (context2, value2, child2) {
      return AppBar(
        title: title ?? const Text(''),
        backgroundColor: backgroundColor,
        actions: widgets,
        leading: goBack(value2, context2),
      );
    });
  }

  @override
  Size get preferredSize => Size.fromHeight(appBar.preferredSize.height);
}
