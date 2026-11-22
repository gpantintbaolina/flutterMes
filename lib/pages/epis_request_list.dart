/// Mis solicitudes de EPIs (pestaña EPIs de la ficha del trabajador en el
/// portal PRL: "Mis solicitudes" + "Crear solicitud").
///
/// Usa [MesDataTablePage] (carga, recarga, pull-to-refresh) con UI propia
/// por registro vía `itemBuilder`.
///
/// `GET api/v1/personal/episRequest?paginate=` devuelve solo las del
/// trabajador logueado y agrupa las de un mismo envío (`batch_lines`).
/// La paginación viene en la raíz (`current_page`/`last_page`), que
/// [MesDataTablePage] también entiende, así que el scroll infinito funciona.
library;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/interfaces_frontend/mes_data_table_item_interface.dart';
import 'package:flutter_application_1/pages/epis_request_logic.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class EpisRequestListPage extends StatefulWidget {
  const EpisRequestListPage({super.key});

  @override
  State<EpisRequestListPage> createState() => _EpisRequestListPageState();
}

class _EpisRequestListPageState extends State<EpisRequestListPage> {
  /// Al cambiar, [MesDataTablePage] recarga la lista.
  bool _reload = false;

  Future<void> _create() async {
    final created = await RoutesV2().episRequestForm(context: context);
    if (created == true && mounted) setState(() => _reload = !_reload);
  }

  // ─── UI ─────────────────────────────────────────────────────────────────

  Widget _statusChip(Map req) =>
      EpisStatusChip(label: EpisRequestLogic.statusName(req));

  Widget _buildCard(BuildContext context, MesDataTableItemInterface item) {
    final req = item.raw;
    final lines = EpisRequestLogic.batchLines(req);
    final responsible = req['responsible'];
    final caption = TextStyle(fontSize: 12, color: Colors.grey.shade600);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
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
                  Icon(Icons.event, size: 13, color: Colors.grey.shade500),
                  const SizedBox(width: 3),
                  Text(EpisRequestLogic.formatDate(req['dayRequest']),
                      style: caption),
                  const Spacer(),
                  _statusChip(req),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                lines.length > 1
                    ? '${lines.length} EPIs solicitados'
                    : EpisRequestLogic.summary(req),
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              if (lines.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    lines
                        .map((l) => '${l['epi_name']} ×${l['quantity']}')
                        .join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: caption,
                  ),
                ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 2,
                children: [
                  if ((req['motivo'] ?? '').toString().isNotEmpty)
                    _iconText(Icons.label_outline, req['motivo'].toString()),
                  if (responsible is Map)
                    _iconText(Icons.person_outline,
                        EpisRequestLogic.responsibleName(responsible)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconText(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.grey.shade600),
          const SizedBox(width: 3),
          Text(text,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
        ],
      );

  void _showDetail(Map req) {
    final lines = EpisRequestLogic.batchLines(req);
    final responsible = req['responsible'];
    final label = TextStyle(fontSize: 12, color: Colors.grey.shade600);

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

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                child: Row(
                  children: [
                    Icon(Icons.health_and_safety_outlined,
                        color: Theme.of(ctx).colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Solicitud #${req['id']}',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                    _statusChip(req),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text('EPIs', style: label),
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
                              if (lines.length > 1) ...[
                                const SizedBox(width: 8),
                                Text('${l['status'] ?? ''}', style: label),
                              ],
                            ],
                          ),
                        )),
                    const SizedBox(height: 8),
                    row('Fecha de solicitud',
                        EpisRequestLogic.formatDate(req['dayRequest'])),
                    row('Motivo', req['motivo']?.toString()),
                    row('Observaciones',
                        req['motivo_observations']?.toString()),
                    row(
                        'Responsable de aprobación',
                        responsible is Map
                            ? EpisRequestLogic.responsibleLabel(responsible)
                            : null),
                    row(
                        'Fecha de respuesta',
                        req['response_date'] == null
                            ? null
                            : EpisRequestLogic.formatDate(
                                req['response_date'])),
                    row(
                        'Fecha de entrega',
                        req['delivery_date'] == null
                            ? null
                            : EpisRequestLogic.formatDate(
                                req['delivery_date'])),
                    row('Comentario del responsable',
                        req['responsible_observations']?.toString()),
                    row('Tu respuesta', req['worker_response']?.toString()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Botón "Crear solicitud" sobre la lista (como en la ficha web).
  Widget _buildHeader() {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ElevatedButton.icon(
        onPressed: _create,
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Crear solicitud'),
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 44),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Mis solicitudes de EPIs',
      // Sin query: MesDataTablePage añade `?isList=true&search=&paginate=10&page=N`.
      urlGet: 'api/v1/personal/episRequest',
      reload: _reload,
      showSearch: false,
      showReloadButton: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      listHeadersWidgets: [_buildHeader()],
      format: (element) => element,
      onClick: (element) => _showDetail(element),
      itemBuilder: _buildCard,
    );
  }
}
