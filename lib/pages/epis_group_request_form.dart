/// Crear solicitud grupal de EPIs (igual que la web,
/// `EpisGroupRequestForm.vue` en `personal/episgrouprequest/create`).
///
/// Comentario general + EPIs (categoría → denominación → variación →
/// cantidad, con comentario por línea). `POST personal/epis/request/create`
/// con `comments` y `details` en JSON.
///
/// La web muestra un "Responsable de aprobación" pero no lo envía y el
/// backend no lo usa, así que aquí no se pide.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/epis_add_epi_card.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/epis_management_logic.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';

class EpisGroupRequestFormPage extends StatefulWidget {
  const EpisGroupRequestFormPage({super.key});

  @override
  State<EpisGroupRequestFormPage> createState() =>
      _EpisGroupRequestFormPageState();
}

class _EpisGroupRequestFormPageState extends State<EpisGroupRequestFormPage> {
  late final String _tenantBase;
  final TextEditingController _commentCtrl = TextEditingController();
  final List<EpisGroupLine> _lines = [];
  bool _submitting = false;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _tenantBase =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  void _add(EpisAddedEpi epi) {
    setState(() {
      _lines.add(EpisGroupLine(
        epiId: epi.epiId,
        name: epi.name,
        quantity: epi.quantity,
        comment: epi.comment,
        photoUrl: EpisRequestLogic.fileUrl(epi.generic?['photo'], _tenantBase),
      ));
      _formError = null;
    });
  }

  Future<void> _editComment(EpisGroupLine l) async {
    final ctrl = TextEditingController(text: l.comment);
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Comentario del EPI'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: l.name,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('Guardar')),
        ],
      ),
    );
    if (text != null && mounted) setState(() => l.comment = text.trim());
  }

  Future<void> _submit() async {
    final err = EpisGroupLogic.validateCreate(_lines);
    if (err != null) {
      setState(() => _formError = err);
      return;
    }
    setState(() {
      _submitting = true;
      _formError = null;
    });
    try {
      final res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/personal/epis/request/create',
        jsonData: FormData.fromMap(EpisGroupLogic.createPayload(
            comments: _commentCtrl.text, lines: _lines)),
      );
      if (!mounted || res == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Solicitud grupal de EPIs enviada'));
      Navigator.of(context).pop(true);
    } on DioException catch (e) {
      final msg = EpisRequestLogic.errorFromDio(e);
      if (mounted) {
        setState(() => _formError = msg);
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(msg));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final n = _lines.length;
    return ScaffoldGetAssetsComponent(
      codeTitle: 'Crear solicitud grupal de EPIs',
      goBack: true,
      padding: 16,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      widgetBottom: EpisBottomBar(
        error: _formError,
        child: EpisPrimaryButton(
          label: n == 0
              ? 'Crear solicitud'
              : 'Crear solicitud ($n ${n == 1 ? 'EPI' : 'EPIs'})',
          icon: Icons.send,
          loading: _submitting,
          onPressed: n == 0 ? null : _submit,
        ),
      ),
      widgetList: [
        EpisSectionCard(
          title: 'Datos de la solicitud',
          icon: Icons.groups_outlined,
          children: [
            TextField(
              controller: _commentCtrl,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Comentario',
                hintText: 'Para qué equipo o trabajo es la solicitud',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
            ),
          ],
        ),
        EpisAddEpiCard(
          tenantBase: _tenantBase,
          withComment: true,
          isAlreadyAdded: (id) => _lines.any((l) => l.epiId == id),
          onAdd: _add,
        ),
        EpisSectionCard(
          title: 'EPIs de la solicitud',
          icon: Icons.inventory_2_outlined,
          trailing: _lines.isEmpty
              ? null
              : EpisTagChip(
                  label: '${EpisGroupLogic.totalUnits(_lines)} uds.',
                  color: primary),
          children: _lines.isEmpty
              ? [const EpisEmptyCart()]
              : _lines
                  .map((l) => GestureDetector(
                        onLongPress: () => _editComment(l),
                        child: EpisCartLine(
                          name: l.name,
                          photoUrl: l.photoUrl,
                          subtitle: l.comment.isEmpty
                              ? 'Mantén pulsado para añadir comentario'
                              : '“${l.comment}”',
                          quantity: l.quantity,
                          onQuantity: (q) => setState(() => l.quantity = q),
                          onRemove: () => setState(() => _lines.remove(l)),
                        ),
                      ))
                  .toList(),
        ),
      ],
    );
  }
}
