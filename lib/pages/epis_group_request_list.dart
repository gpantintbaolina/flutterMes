/// Solicitudes grupales de EPIs (entrada del módulo `epis_group_request`,
/// como `personal/episgrouprequest` en la web): listado + "Crear solicitud
/// grupal". `GET personal/epis/request/list` (el backend filtra las de un
/// Jefe de Equipo a las suyas).
library;

import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/epis_group_request_sheet.dart';
import 'package:flutter_application_1/components/epis_ui.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/interfaces_frontend/mes_data_table_item_interface.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';

class EpisGroupRequestListPage extends StatefulWidget {
  const EpisGroupRequestListPage({super.key});

  @override
  State<EpisGroupRequestListPage> createState() =>
      _EpisGroupRequestListPageState();
}

class _EpisGroupRequestListPageState extends State<EpisGroupRequestListPage> {
  bool _reload = false;

  Future<void> _create() async {
    final created = await RoutesV2().episGroupRequestForm(context: context);
    if (created == true && mounted) setState(() => _reload = !_reload);
  }

  Widget _buildCard(BuildContext context, MesDataTableItemInterface item) =>
      EpisGroupRequestCard(
        group: item.raw,
        // Solo consulta: se aprueba desde "Aprobación de Solicitudes".
        onTap: () => EpisGroupRequestSheet.show(context,
            group: item.raw, canApprove: false),
      );

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Solicitudes grupales de EPIs',
      urlGet: 'api/v1/personal/epis/request/list',
      moreFilters: '&down_at=false',
      reload: _reload,
      showSearch: false,
      showReloadButton: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      listHeadersWidgets: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: EpisPrimaryButton(
            label: 'Crear solicitud grupal',
            icon: Icons.group_add_outlined,
            onPressed: _create,
          ),
        ),
      ],
      format: (e) => e,
      itemBuilder: _buildCard,
    );
  }
}
