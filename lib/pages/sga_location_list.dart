import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_elevator_component.dart';

import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:qr_flutter/qr_flutter.dart';

class SgaLocationList extends StatefulWidget {
  const SgaLocationList({super.key});

  @override
  State<SgaLocationList> createState() => _SgaLocationListState();
}

class _SgaLocationListState extends State<SgaLocationList> {
  bool reloder = false;
  static const int _maxNameChars = 20;

  String _buildQrJson({required String name, required String provider}) {
    final data = {
      'nombre': _truncateName(name),
      'proveedor': provider.trim(),
      'fecha': _formatLatinDate(DateTime.now()),
    };
    return jsonEncode(data);
  }

  String _formatLatinDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  String _truncateName(String value) {
    final v = value.trim();
    return v.length > _maxNameChars ? v.substring(0, _maxNameChars) : v;
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Ubicaciones SGA',
      urlGet: 'api/v1/sga/locationsv2',
      reload: reloder,
      longstring: 50,
      widgetsAppbar: [
        IconButton(
          icon: Icon(Icons.add_to_photos_rounded,
              color: Theme.of(context).colorScheme.onPrimary),
          onPressed: () {
            setState(() {
              reloder = !reloder;
            });
          },
        )
      ],
      onClick: (element) async {},
      format: (element) {
        final nameJSon = jsonDecode(element?['delivery_note']?['meta']);
        final qrJson = _buildQrJson(
            name: element['label_name'], provider: element?['provider']);
        return {
          'QR': Center(
            child: QrImageView(
              backgroundColor: Colors.white,
              data: qrJson,
              version: QrVersions.auto,
              size: 120,
            ),
          ),
          'gp_id': element?['id'] ?? '',
          'Articulo': nameJSon?['descripcion'] ?? '',
          'Usuario que validó': element?['user']?['fullName'] ?? '',
          'Fecha de recepción': element?['date'] ?? '',
          'Daños de empaque': element?['packaging_damage'] == 1 ? 'Si' : 'No ',
          'Articulos a guardar': element?['saved'] ?? '',
          'Acciones': Column(children: [
            ButtonElevatorComponent(
                child: 'Agregar Ubicación',
                colorString: Theme.of(context).colorScheme.primary,
                colorBg: Theme.of(context).colorScheme.surface,
                onPressed: () async {
                  await RoutesV2().sgaLocationsForm(
                    context: context,
                    idArticle: element['sga_article_id'],
                    amountArticles: element['saved'],
                    idForm: element['id'],
                  );
                  setState(() {
                    reloder = !reloder;
                  });
                }),
            ButtonElevatorComponent(
                child: 'Cross Docking',
                colorString: Theme.of(context).colorScheme.primary,
                colorBg: Theme.of(context).colorScheme.surface,
                onPressed: () async {
                  await RoutesV2().sgaLocationsCrossDockingForm(
                    context: context,
                    amountArticles: element['saved'],
                  );
                })
          ])
        };
      },
    );
  }
}
