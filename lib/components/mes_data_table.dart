import 'package:cross_scroll/cross_scroll.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/traslate.dart';
import 'package:flutter_application_1/hooks/reduce_string.dart';

class MesDataTableComponent extends StatelessWidget {
  final List<Map> info;

  const MesDataTableComponent({super.key, required this.info});

  List<DataColumn> headers(context) {
    final List<DataColumn> headersRaw = [];
    final headers = info.isEmpty ? [] : info[0].keys.toList();
    for (var element in headers) {
      headersRaw.add(
        DataColumn(
          label: Expanded(
            child: Text(
              traslate(context: context, code: element),
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
          ),
        ),
      );
    }
    return headersRaw;
  }

  List<DataRow> registers() {
    final List<DataRow> registers = [];
    for (var element in info) {
      registers.add(DataRow(
        onLongPress: () {},
        cells: cells(element.values.toList()),
      ));
    }
    return registers;
  }

  List<DataCell> cells(register) {
    final List<DataCell> cells = [];
    for (var register in register) {
      cells.add(
        DataCell(Text(reduceString(register.toString(), longitudMaxima: 20))),
      );
    }
    return cells;
  }

  @override
  Widget build(BuildContext context) {
    return info.isEmpty
        ? const Text('')
        : CrossScroll(
            child: DataTable(
              columns: headers(context),
              rows: registers(),
            ),
          );
  }
}
