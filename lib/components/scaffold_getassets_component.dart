import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';

class ScaffoldGetAssetsComponent extends StatelessWidget {
  final List<Widget> widgetList;
  final String? codeTitle;
  final bool? goBack;
  const ScaffoldGetAssetsComponent(
      {super.key, required this.widgetList, this.goBack, this.codeTitle});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: BaseAppBar(goBackBool: goBack, titleCode: codeTitle),
        resizeToAvoidBottomInset: true,
        body: Padding(
          padding: const EdgeInsets.all(32),
          child: SingleChildScrollView(
            child: Column(
                // mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: widgetList),
          ),
        ));
  }
}
