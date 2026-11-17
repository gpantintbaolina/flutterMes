import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/title_single_component.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/provider/history_provider.dart';
import 'package:provider/provider.dart';

AppBar appBar = AppBar();

class BaseAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? titleCode;
  // final Widget childWidget;
  final List<Widget>? widgets;
  final bool? goBackBool;
  final bool? goBackNavigator;
  final bool? centerTitle;

  /// you can add more fields that meet your needs

  const BaseAppBar(
      {Key? key,
      this.titleCode,
      this.widgets,
      this.goBackBool,
      this.goBackNavigator,
      this.centerTitle})
      : super(key: key);

  Widget? goBack(HistoryLogProvider value2, BuildContext context) {
    Color backgroundColor = Theme.of(context).colorScheme.surface;
    if (goBackBool != null && goBackBool == true) {
      return TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: Icon(
            Icons.arrow_back,
            color: backgroundColor,
          ));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    Color backgroundColor = Theme.of(context).colorScheme.primary;
    return Consumer<HistoryLogProvider>(builder: (context2, value2, child2) {
      return AppBar(
        title: TitleComponent(
            colorString: Theme.of(context).colorScheme.surface,
            size: 16,
            textContent: traslate(context: context, code: titleCode ?? '')),
        centerTitle: centerTitle,
        backgroundColor: backgroundColor,
        actions: widgets,
        automaticallyImplyLeading: goBackBool != null && goBackBool == true,
        leading: goBack(value2, context2),
      );
    });
  }

  @override
  Size get preferredSize => Size.fromHeight(appBar.preferredSize.height);
}
