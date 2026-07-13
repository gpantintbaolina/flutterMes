import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/pages/sga_albaran_reception_detail.dart';

class SgaAlbaranReceptionList extends StatefulWidget {
  const SgaAlbaranReceptionList({super.key});

  @override
  State<SgaAlbaranReceptionList> createState() =>
      _SgaAlbaranReceptionListState();
}

class _SgaAlbaranReceptionListState extends State<SgaAlbaranReceptionList> {
  static const Map<String, String> _statusLabels = {
    'processed': 'Procesado',
    'pending': 'Pendiente',
    'partial': 'Parcial',
  };

  void _openDetail(BuildContext context, Map element) {
    final id = element['#id'];
    if (id == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SgaAlbaranReceptionDetail(id: id as int),
    );
  }

  Map<String, dynamic> _formatElement(dynamic element) {
    final status = element['status']?.toString();
    final List lines = element['lines'] is List ? element['lines'] : [];
    final int linesTotal = lines.length;
    final int linesPending =
        lines.where((l) => l is Map && l['status'] == 'pending').length;
    final warehouseRaw = element['warehouse'];
    final warehouse = warehouseRaw is Map && warehouseRaw.isNotEmpty
        ? warehouseRaw['name']?.toString() ?? ''
        : '';
    return {
      'gp_id': element['id'] ?? '',
      'Nº Albarán': element['id_albaran']?.toString() ?? '',
      'Fecha recepción': element['reception_date']?.toString() ?? '',
      'Almacén': warehouse,
      'Nº Pedido': element['n_pedido']?.toString() ?? '',
      'Estado': _statusLabels[status] ?? status ?? '',
      'Fotos': (jsonDecode(element['images_report']) ?? []).length.toString(),
      'Líneas pendientes': '$linesPending',
      '#id': element['id'] is int
          ? element['id']
          : int.tryParse(element['id']?.toString() ?? ''),
    };
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Recepciones de Albarán',
      urlGet: 'api/v1/sga/albaran/receptions/list',
      widgetsAppbar: const [],
      longstring: 50,
      onClick: (element) => _openDetail(context, element as Map),
      format: _formatElement,
    );
  }
}
