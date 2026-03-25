import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:provider/provider.dart';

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
      body: Column(
        children: [
          Consumer<ConnectivityProvider>(
            builder: (_, connectivity, __) {
              if (connectivity.isOnline) return const SizedBox.shrink();
              return Material(
                color: Colors.orange.shade700,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 6),
                    child: Row(
                      children: [
                        Icon(Icons.cloud_off,
                            size: 20, color: Colors.white),
                        const SizedBox(width: 8),
                        Text('Sin conexión. Los cambios se guardarán al reconectar.',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(padding ?? 24),
              child: SingleChildScrollView(
                child: Form(
                  key: keyForm,
                  child: Column(
                    crossAxisAlignment:
                        crossAxisAlignment ?? CrossAxisAlignment.center,
                    children: widgetList),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: widgetBottom,
      floatingActionButtonLocation: floatingActionButtonLocation,
      floatingActionButton: floatingActionButton,
    );
  }
}
