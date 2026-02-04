import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class SgaLocationList extends StatefulWidget {
  const SgaLocationList({super.key});

  @override
  State<SgaLocationList> createState() => _SgaLocationListState();
}

class _SgaLocationListState extends State<SgaLocationList> {
  bool reloder = false;
  // Selector desde API

  Future<void> updateArticle(id) async {
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        urlPath:
            'api/v1/sga/articles/in/shelf/updateJustReserved', // ajustar si aplica
        jsonData: FormData.fromMap({
          'id': id,
          'reserved': 0,
        }), // ajustar si aplica
      );
      if (mounted) {
        snackBarFinalSucessFull(
            context: context, e: 'Artículo actualizado correctamente');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudo actualizar el artículo'),
        );
      }
    } finally {
      setState(() {
        reloder = !reloder; // refrescar tabla
      });
    }
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BaseAppBar(
        titleCode: 'Ubicaciones SGA',
        goBackBool: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: SizedBox(
                width: 200,
                child: ButtonElevatorComponent(
                    child: 'Agregar Ubicación',
                    colorString: Theme.of(context).colorScheme.primary,
                    colorBg: Theme.of(context).colorScheme.surface,
                    onPressed: () async {
                      await RoutesV2().sgaLocationsForm(
                        context: context,
                      );
                      setState(() {
                        reloder = !reloder;
                      });
                    }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Flexible(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text(
                      'o',
                    ),
                  ),
                  Flexible(child: Divider())
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: SizedBox(
                width: 200,
                child: ButtonElevatorComponent(
                    child: 'Cross Docking',
                    colorString: Theme.of(context).colorScheme.surface,
                    colorBg: Theme.of(context).colorScheme.onSurface,
                    onPressed: 1 == 1
                        ? null
                        : () async {
                            await RoutesV2().sgaLocationsCrossDockingForm(
                              context: context,
                            );
                            setState(() {
                              reloder = !reloder;
                            });
                          }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
