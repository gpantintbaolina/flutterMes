import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/app_bar.dart' show BaseAppBar;
import 'package:flutter_application_1/components/text_button_with_icon_bool.dart';
import 'package:flutter_application_1/config/routes.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/provider/connectivity_provider.dart';
import 'package:provider/provider.dart';

class SgaInventoryTasks extends StatefulWidget {
  const SgaInventoryTasks({super.key});

  @override
  State<SgaInventoryTasks> createState() => _SgaInventoryTasksState();
}

class _SgaInventoryTasksState extends State<SgaInventoryTasks> {
  final List<String> labels = ['Activas', 'Completadas'];
  String _activeFilter = 'Activas';
  String _moreFilters = '&status=pending,in_progress,paused';
  bool reloader = true;

  static const _statusLabels = {
    'pending': 'Pendiente',
    'in_progress': 'En progreso',
    'paused': 'Pausada',
    'completed': 'Completada',
  };

  String _formatMySubmittedAt(dynamic raw) {
    if (raw == null) return 'Sin Iniciar';
    final str = raw.toString();
    if (str.isEmpty) return 'Sin Iniciar';
    final parsed = DateTime.tryParse(str);
    if (parsed == null) return str;
    final local = parsed.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
  }

  Map formatElement(dynamic element) {
    final rawStatus = element['status']?.toString() ?? '';
    final rawMySubmittedAt = element['my_submitted_at'];
    return {
      'gp_id': element['id'] ?? '',
      // Clave oculta (el listado ignora las que llevan '#'): permite al onClick
      // saber si YA envié mis conteos para bloquear la reentrada de edición.
      '#my_submitted_at': rawMySubmittedAt,
      'Estado': _statusLabels[rawStatus] ?? rawStatus,
      'Almacén': element['warehouse']?['name'] ?? '',
      'Modo': element['mode'] == 'blind' ? 'Ciego' : 'Informado',
      'Fecha programada': element['scheduled_at'] ?? '',
      'Slots': element['slots_count']?.toString() ?? '0',
      'Artículos': element['articles_count']?.toString() ?? '0',
      'Mi envío': _formatMySubmittedAt(rawMySubmittedAt),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Selector<ConnectivityProvider, bool>(
      selector: (_, c) => c.isOnline,
      builder: (context, isOnline, _) {
        if (!isOnline) {
          return Scaffold(
            appBar: const BaseAppBar(
              titleCode: 'Inventario — Mis tareas',
              goBackBool: true,
            ),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: Text(
                  'Sin conexión — accede cuando tengas red para ver tus tareas de inventario.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        return MesDataTablePage(
          codeTitle: 'Inventario — Mis tareas',
          urlGet: 'api/v1/sga/inventory-tasks/my-tasks',
          moreFilters: _moreFilters,
          reload: reloader,
          longstring: 500,
          coloring: ColorsCards(key: 'Estado', colors: {
            'Pendiente': Colors.orange,
            'En progreso': Theme.of(context).colorScheme.primary,
            'Pausada': Colors.blueGrey,
            'Completada': Colors.green,
          }),
          onClick: (element) async {
            final mySubmittedAt = element['#my_submitted_at'];
            if (mySubmittedAt != null && mySubmittedAt.toString().isNotEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Ya enviaste tus conteos para esta tarea.')),
              );
              return;
            }
            final id = element['gp_id'];
            if (id == null || id.toString().isEmpty) return;
            final taskId = int.tryParse(id.toString()) ?? 0;
            if (taskId == 0) return;
            await RoutesV2()
                .sgaInventoryWorkOrder(taskId: taskId, context: context);
            setState(() => reloader = !reloader);
          },
          listHeadersWidgets: [
            Wrap(
              runSpacing: -5,
              spacing: -5,
              children: [
                TextButtonWithIconBool(
                  label: labels[0],
                  onClick: (a) {
                    setState(() {
                      _activeFilter = labels[0];
                      _moreFilters = '&status=pending,in_progress';
                    });
                  },
                  enable: _activeFilter == labels[0],
                ),
                TextButtonWithIconBool(
                  label: labels[1],
                  onClick: (a) {
                    setState(() {
                      _activeFilter = labels[1];
                      _moreFilters = '&status=completed';
                    });
                  },
                  enable: _activeFilter == labels[1],
                ),
              ],
            )
          ],
          format: formatElement,
        );
      },
    );
  }
}
