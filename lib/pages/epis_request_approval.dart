/// Aprobación de solicitudes de EPIs (igual que la web,
/// `MesPersonalEpisRequestApproval.vue` en `personal/episRequestApproval`).
///
/// - **Individual**: `GET personal/episRequest?consolidated=1` (agrupa los
///   envíos con varios EPIs). Las "Solicitado" se aprueban o rechazan con
///   comentario: `POST episRequest/approval/create`.
/// - **Grupal**: `GET personal/epis/request/list`. Las "Pendiente" se
///   deciden línea a línea ([EpisGroupRequestSheet]).
///
/// Cada pestaña es un [MesDataTablePage] con `itemBuilder`.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart';
import 'package:flutter_application_1/components/epis_group_request_sheet.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/interfaces_frontend/mes_data_table_item_interface.dart';
import 'package:flutter_application_1/pages/epis_management_logic.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/shared_preferences.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:provider/provider.dart';

class EpisRequestApprovalPage extends StatefulWidget {
  const EpisRequestApprovalPage({super.key});

  @override
  State<EpisRequestApprovalPage> createState() =>
      _EpisRequestApprovalPageState();
}

class _EpisRequestApprovalPageState extends State<EpisRequestApprovalPage> {
  bool _reloadInd = false;
  bool _reloadGrp = false;
  late final String _tenantBase;

  @override
  void initState() {
    super.initState();
    _tenantBase =
        Provider.of<SharedPreferencesProvider>(context, listen: false).tenant;
  }

  // ─── Individual ─────────────────────────────────────────────────────────

  Widget _buildIndividualCard(
      BuildContext context, MesDataTableItemInterface item) {
    final req = item.raw;
    final lines = EpisRequestLogic.batchLines(req);
    final requester = EpisApprovalLogic.requesterName(req);
    final pending = EpisApprovalLogic.canApproveIndividual(req);
    final motivo = '${req['motivo'] ?? ''}';
    return EpisListCard(
      onTap: () => _openIndividual(req),
      accent: pending ? Colors.amber.shade700 : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('#${req['id']}',
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              EpisIconText(
                  icon: Icons.event,
                  text: EpisRequestLogic.formatDate(req['dayRequest'])),
              const Spacer(),
              EpisStatusChip(label: EpisRequestLogic.statusName(req)),
            ],
          ),
          const SizedBox(height: 8),
          if (requester.isNotEmpty)
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.12),
                  child: Text(requester.characters.first.toUpperCase(),
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(requester,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          const SizedBox(height: 6),
          Text(
            lines.length > 1
                ? '${lines.length} EPIs: ${lines.map((l) => '${l['epi_name']} ×${l['quantity']}').join(', ')}'
                : EpisRequestLogic.summary(req),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade800),
          ),
          if (motivo.isNotEmpty) ...[
            const SizedBox(height: 6),
            EpisIconText(icon: Icons.label_outline, text: motivo),
          ],
        ],
      ),
    );
  }

  Future<void> _openIndividual(Map req) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _IndividualApprovalSheet(
        request: req,
        tenantBase: _tenantBase,
      ),
    );
    if (done == true && mounted) setState(() => _reloadInd = !_reloadInd);
  }

  // ─── Grupal ─────────────────────────────────────────────────────────────

  Widget _buildGroupCard(BuildContext context, MesDataTableItemInterface item) {
    return EpisGroupRequestCard(
      group: item.raw,
      onTap: () async {
        final done = await EpisGroupRequestSheet.show(context,
            group: item.raw, canApprove: true);
        if (done && mounted) setState(() => _reloadGrp = !_reloadGrp);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: BaseAppBar(
            goBackBool: true, titleCode: 'Aprobación de Solicitudes de EPIs'),
        body: Column(
          children: [
            Material(
              color: Colors.white,
              child: TabBar(
                labelColor: primary,
                indicatorColor: primary,
                unselectedLabelColor: Colors.grey.shade600,
                tabs: const [
                  Tab(icon: Icon(Icons.person_outline), text: 'Individual'),
                  Tab(icon: Icon(Icons.groups_outlined), text: 'Grupal'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  MesDataTablePage(
                    baseApp: true,
                    codeTitle: 'Solicitudes de EPIs',
                    urlGet: 'api/v1/personal/episRequest',
                    moreFilters: '&consolidated=1&down_at=false',
                    reload: _reloadInd,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    format: (e) => e,
                    itemBuilder: _buildIndividualCard,
                  ),
                  MesDataTablePage(
                    baseApp: true,
                    codeTitle: 'Solicitudes grupales',
                    urlGet: 'api/v1/personal/epis/request/list',
                    moreFilters: '&down_at=false',
                    reload: _reloadGrp,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    format: (e) => e,
                    itemBuilder: _buildGroupCard,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hoja "Aprobar Solicitud de EPIs" (individual). Si ya no está en
/// "Solicitado" muestra solo el detalle.
class _IndividualApprovalSheet extends StatefulWidget {
  final Map request;
  final String tenantBase;

  const _IndividualApprovalSheet(
      {required this.request, required this.tenantBase});

  @override
  State<_IndividualApprovalSheet> createState() =>
      _IndividualApprovalSheetState();
}

class _IndividualApprovalSheetState extends State<_IndividualApprovalSheet> {
  final TextEditingController _commentCtrl = TextEditingController();
  bool? _sending; // true = aprobando, false = rechazando
  String? _error;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(bool approve) async {
    setState(() {
      _sending = approve;
      _error = null;
    });
    try {
      final res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/personal/episRequest/approval/create',
        loader: false,
        jsonData: FormData.fromMap(EpisApprovalLogic.individualPayload(
          requestId: EpisRequestLogic.toInt(widget.request['id'])!,
          approve: approve,
          comments: _commentCtrl.text,
        )),
      );
      if (!mounted || res == null) return;
      ScaffoldMessenger.of(context).showSnackBar(snackBarFinalSuccessful(
          approve ? 'Solicitud aprobada' : 'Solicitud rechazada'));
      Navigator.of(context).pop(true);
    } on DioException catch (e) {
      if (mounted) setState(() => _error = EpisRequestLogic.errorFromDio(e));
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final lines = EpisRequestLogic.batchLines(req);
    final canApprove = EpisApprovalLogic.canApproveIndividual(req);
    final label = TextStyle(fontSize: 12, color: Colors.grey.shade600);
    final photo =
        EpisRequestLogic.fileUrl(req['motivo_photo'], widget.tenantBase);

    Widget row(String l, String? v) => (v == null || v.trim().isEmpty)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l, style: label),
                const SizedBox(height: 2),
                Text(v, style: const TextStyle(fontSize: 14)),
              ],
            ),
          );

    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EpisSheetHeader(
                title: canApprove
                    ? 'Aprobar solicitud de EPIs'
                    : 'Solicitud #${req['id']}',
                icon: Icons.fact_check_outlined,
                trailing:
                    EpisStatusChip(label: EpisRequestLogic.statusName(req)),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    row('Solicitado por', EpisApprovalLogic.requesterName(req)),
                    row('Fecha de solicitud',
                        EpisRequestLogic.formatDate(req['dayRequest'])),
                    Text(
                        lines.length > 1
                            ? 'EPIs del envío (${lines.length})'
                            : 'EPI',
                        style: label),
                    const SizedBox(height: 6),
                    ...lines.map((l) => Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade200),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('${l['epi_name'] ?? 'EPI'}',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                              ),
                              Text('×${l['quantity'] ?? 1}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        )),
                    const SizedBox(height: 8),
                    row('Motivo', req['motivo']?.toString()),
                    row('Observaciones',
                        req['motivo_observations']?.toString()),
                    if (photo != null) ...[
                      Text('Fotografía', style: label),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(photo,
                            height: 160,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink()),
                      ),
                      const SizedBox(height: 10),
                    ],
                    row('Respuesta del trabajador',
                        req['worker_response']?.toString()),
                    row('Comentario del responsable',
                        req['responsible_observations']?.toString()),
                    if (canApprove) ...[
                      const SizedBox(height: 4),
                      TextField(
                        controller: _commentCtrl,
                        minLines: 1,
                        maxLines: 3,
                        onChanged: (_) => setState(() => _error = null),
                        decoration: InputDecoration(
                          labelText: 'Comentario (opcional)',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                          isDense: true,
                        ),
                      ),
                    ],
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(_error!,
                            style: TextStyle(
                                fontSize: 12.5, color: Colors.red.shade700)),
                      ),
                  ],
                ),
              ),
              if (canApprove) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: EpisPrimaryButton(
                          label: 'Rechazar',
                          icon: Icons.close,
                          color: Colors.red.shade600,
                          loading: _sending == false,
                          onPressed:
                              _sending != null ? null : () => _send(false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: EpisPrimaryButton(
                          label: 'Aprobar',
                          icon: Icons.check,
                          color: Colors.green.shade600,
                          loading: _sending == true,
                          onPressed:
                              _sending != null ? null : () => _send(true),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
