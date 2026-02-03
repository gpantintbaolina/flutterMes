import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/text_single_component.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/final/error_message.dart';

class ReplacementListComponentGmaoOperations extends StatefulWidget {
  final String label;
  final int id;
  final int idOrder;
  final void Function(String)? sendComment;
  final void Function(bool?)? onChanged;
  const ReplacementListComponentGmaoOperations(
      {super.key,
      this.onChanged,
      this.sendComment,
      required this.idOrder,
      required this.id,
      required this.label});

  @override
  State<ReplacementListComponentGmaoOperations> createState() =>
      _ReplacementListComponentGmaoOperationsState();
}

class _ReplacementListComponentGmaoOperationsState
    extends State<ReplacementListComponentGmaoOperations> {
  List<Map<dynamic, dynamic>> list = [];

  updateList(a) {
    // final finder = list.indexWhere((element) => element['id'] == a['ID']);
    // // finder['select'] = 1;
    // // list[finder]['select'] = 0;
    setState(() {
      list = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return TextButton(
        onPressed: () async {
          try {
            // ignore: use_build_context_synchronously
            final response = await GetHttpClientCustom().getDio(
                context: context, urlPath: 'api/v1/gmao/spasset/${widget.id}');

            final List response01 = response['data'] ?? [];
            if (response01.isEmpty) {
              // ignore: use_build_context_synchronously
              ScaffoldMessenger.of(context).showSnackBar(
                  snackBarFinalError('Dicho activo no cuenta con recambios'));
            } else {
              // ignore: use_build_context_synchronously
              if (mounted) {
                RoutesV2().gmaoRemplamentForOperationPage(
                    id: widget.id, idOrder: widget.idOrder, context: context);
              }
            }
          } on DioException catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(snackBarFinalError(errorMessage(e)));
            }
          }
        },
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              // color: Theme.of(context).colorScheme.primary,
              border: Border.all(
                  color: widget.onChanged == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary),
              borderRadius: BorderRadius.circular(100)),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            direction: Axis.horizontal,
            children: [
              Icon(Icons.precision_manufacturing,
                  color: widget.onChanged == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: TextSingleComponent(
                  textContent: widget.label,
                  colorString: widget.onChanged == null
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary,
                ),
              )
            ],
          ),
        ));
  }
}
