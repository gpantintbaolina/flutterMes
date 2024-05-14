import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';

class ScaffoldGetAssetsComponent extends StatelessWidget {
  final List<Widget> widgetList;
  final String? codeTitle;
  final bool? goBack;
  final Widget? widgetBottom;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final List<Widget>? listWidgetBaseAppBar;
  const ScaffoldGetAssetsComponent(
      {super.key,
      this.listWidgetBaseAppBar,
      required this.widgetList,
      this.floatingActionButtonLocation,
      this.goBack,
      this.floatingActionButton,
      this.codeTitle,
      this.widgetBottom});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BaseAppBar(
          goBackBool: goBack,
          titleCode: codeTitle,
          widgets: listWidgetBaseAppBar),
      resizeToAvoidBottomInset: true,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
              // mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: widgetList),
        ),
      ),
      bottomNavigationBar: widgetBottom,
      floatingActionButtonLocation: floatingActionButtonLocation,
      floatingActionButton: floatingActionButton,
    );
  }
}
