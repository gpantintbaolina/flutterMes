/// Solicitud grupal de EPIs: tarjeta de listado y hoja de detalle /
/// aprobación (como el diálogo "Aprobar Solicitud Grupal de EPIs" de
/// `MesPersonalEpisRequestApproval.vue`).
///
/// La aprobación es por línea: cada EPI se aprueba o rechaza con su motivo,
/// más un comentario general. `POST epis/request/approval/create`.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/pages/epis_management_logic.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';
import 'package:flutter_application_1/services/httpClient.dart';

/// Tarjeta de una solicitud grupal en un listado.
class EpisGroupRequestCard extends StatelessWidget {
  final Map group;
  final VoidCallback? onTap;

  const EpisGroupRequestCard({super.key, required this.group, this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = group;
    final requester = EpisGroupLogic.requesterName(g);
    final comments = '${g['comments'] ?? ''}'.trim();
    final pending = EpisGroupLogic.canApprove(g);
    return EpisListCard(
      onTap: onTap,
      accent: pending ? Colors.amber.shade700 : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('#${g['id']}',
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              EpisIconText(
                  icon: Icons.event,
                  text: EpisRequestLogic.formatDate(g['request_date'])),
              const Spacer(),
              EpisStatusChip(label: EpisGroupLogic.statusName(g)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.groups_outlined,
                  size: 18, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 6),
              Text('Solicitud grupal · ${g['total_quantity'] ?? 0} uds.',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
          if (comments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(comments,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            ),
          if (requester.isNotEmpty) ...[
            const SizedBox(height: 6),
            EpisIconText(icon: Icons.person_outline, text: requester),
          ],
        ],
      ),
    );
  }
}

class EpisGroupRequestSheet extends StatefulWidget {
  final Map group;

  /// Permite aprobar/rechazar si la solicitud está pendiente.
  final bool canApprove;

  const EpisGroupRequestSheet(
      {super.key, required this.group, required this.canApprove});

  /// Devuelve `true` si se envió la aprobación.
  static Future<bool> show(BuildContext context,
      {required Map group, required bool canApprove}) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) =>
          EpisGroupRequestSheet(group: group, canApprove: canApprove),
    );
    return res == true;
  }

  @override
  State<EpisGroupRequestSheet> createState() => _EpisGroupRequestSheetState();
}

class _EpisGroupRequestSheetState extends State<EpisGroupRequestSheet> {
  List<EpisGroupDetailDecision> _details = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  final TextEditingController _commentCtrl = TextEditingController();

  bool get _approveMode =>
      widget.canApprove && EpisGroupLogic.canApprove(widget.group);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/personal/epis/request/detail/list'
            '?request_id=${widget.group['id']}',
        loader: false,
      );
      if (mounted) {
        setState(() => _details = EpisRequestLogic.parseList(res)
            .map(EpisGroupDetailDecision.fromDetail)
            .toList());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setAll(String status) {
    setState(() {
      for (final d in _details) {
        d.status = status;
      }
      _error = null;
    });
  }

  Future<void> _send() async {
    final err = EpisGroupLogic.validateDecisions(_details);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final res = await GetHttpClientCustom().postDio(
        context: context,
        urlPath: 'api/v1/personal/epis/request/approval/create',
        loader: false,
        jsonData: FormData.fromMap(EpisGroupLogic.approvalPayload(
          requestId: EpisRequestLogic.toInt(widget.group['id'])!,
          comments: _commentCtrl.text,
          decisions: _details,
        )),
      );
      if (!mounted || res == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalSuccessful('Solicitud grupal actualizada'));
      Navigator.of(context).pop(true);
    } on DioException catch (e) {
      if (mounted) setState(() => _error = EpisRequestLogic.errorFromDio(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _buildLine(EpisGroupDetailDecision d) {
    final decided = d.status;
    final borderColor = decided == 'approved'
        ? Colors.green.shade200
        : decided == 'rejected'
            ? Colors.red.shade200
            : Colors.grey.shade200;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(d.name,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              Text('×${d.quantity}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
          if (d.requesterComment.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('“${d.requesterComment}”',
                  style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey.shade600)),
            ),
          if (_approveMode) ...[
            const SizedBox(height: 8),
            SegmentedButton<String>(
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: 'approved',
                    label: const Text('Aprobar'),
                    icon: Icon(Icons.check, color: Colors.green.shade700)),
                ButtonSegment(
                    value: 'rejected',
                    label: const Text('Rechazar'),
                    icon: Icon(Icons.close, color: Colors.red.shade700)),
              ],
              selected: {if (d.status != null) d.status!},
              onSelectionChanged: (s) => setState(() {
                d.status = s.isEmpty ? null : s.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 8),
            TextField(
              onChanged: (v) => d.comment = v,
              decoration: InputDecoration(
                hintText: d.status == 'rejected'
                    ? 'Motivo del rechazo'
                    : 'Motivo de aprobación/rechazo (opcional)',
                isDense: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ] else if (decided != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: EpisStatusChip(
                    label: decided == 'approved' ? 'Aprobada' : 'Rechazada'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final requester = EpisGroupLogic.requesterName(g);
    final comments = '${g['comments'] ?? ''}'.trim();
    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EpisSheetHeader(
                title: _approveMode
                    ? 'Aprobar solicitud grupal'
                    : 'Solicitud grupal #${g['id']}',
                icon: Icons.groups_outlined,
                trailing: EpisStatusChip(label: EpisGroupLogic.statusName(g)),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        EpisIconText(
                            icon: Icons.event,
                            text:
                                EpisRequestLogic.formatDate(g['request_date'])),
                        if (requester.isNotEmpty)
                          EpisIconText(
                              icon: Icons.person_outline, text: requester),
                        EpisIconText(
                            icon: Icons.inventory_2_outlined,
                            text: '${g['total_quantity'] ?? 0} uds.'),
                      ],
                    ),
                    if (comments.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(comments,
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey.shade800)),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text('EPIs (${_details.length})',
                            style: TextStyle(
                                fontSize: 12.5, color: Colors.grey.shade700)),
                        const Spacer(),
                        if (_approveMode && _details.isNotEmpty) ...[
                          TextButton(
                              onPressed: () => _setAll('approved'),
                              child: const Text('Aprobar todo')),
                          TextButton(
                              onPressed: () => _setAll('rejected'),
                              style: TextButton.styleFrom(
                                  foregroundColor: Colors.red.shade700),
                              child: const Text('Rechazar todo')),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else
                      ..._details.map(_buildLine),
                    if (_approveMode) ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: _commentCtrl,
                        minLines: 1,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: 'Comentario general',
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
              if (_approveMode) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: EpisPrimaryButton(
                    label: 'Enviar decisión',
                    icon: Icons.send,
                    loading: _sending,
                    onPressed: _loading ? null : _send,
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
