import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';

class ScaffoldGetAssetsComponent extends StatelessWidget {
  final List<Widget> widgetList;
  final String? codeTitle;
  final bool? goBack;
  final GlobalKey<FormState>? keyForm;
  final Widget? widgetBottom;
  final Widget? floatingActionButton;
  final double? padding;
  final CrossAxisAlignment? crossAxisAlignment;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final List<Widget>? listWidgetBaseAppBar;
  const ScaffoldGetAssetsComponent(
      {super.key,
      required this.widgetList,
      this.listWidgetBaseAppBar,
      this.keyForm,
      this.crossAxisAlignment,
      this.floatingActionButtonLocation,
      this.goBack,
      this.floatingActionButton,
      this.codeTitle,
      this.padding,
      this.widgetBottom});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: BaseAppBar(
          goBackBool: goBack,
          titleCode: codeTitle,
          widgets: listWidgetBaseAppBar),
      resizeToAvoidBottomInset: true,
      body: Padding(
        padding: EdgeInsets.all(padding ?? 24),
        child: SingleChildScrollView(
          child: Form(
            key: keyForm,
            child: Column(
                // mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment:
                    crossAxisAlignment ?? CrossAxisAlignment.center,
                children: widgetList),
          ),
        ),
      ),
      bottomNavigationBar: widgetBottom,
      floatingActionButtonLocation: floatingActionButtonLocation,
      floatingActionButton: floatingActionButton,
    );
  }
}
