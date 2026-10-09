/// Almacenes en los que opera el usuario (asignaciones de "Usuarios por almacén").
///
/// Los selectores de almacén de ORIGEN / trabajo usan [kSgaMyWarehousesPath],
/// que el backend filtra por las asignaciones del usuario autenticado. Los
/// selectores de DESTINO (traslados, crossdocking) siguen listando todos,
/// porque se envía mercancía a almacenes en los que uno no trabaja.
library;

import 'package:flutter/material.dart';

/// Lista de almacenes activos asignados al usuario.
const String kSgaMyWarehousesPath =
    'api/v1/sga/warehouses/list?available=1&mine=1';

const String kSgaNoWarehouseMessage =
    'No tienes almacenes asignados. Pide que te den de alta como usuario de '
    'almacén para poder operar.';

/// Id a dejar seleccionado: el actual si sigue en la lista; si no, el primero.
dynamic sgaDefaultWarehouseId(List<dynamic> warehouses, [dynamic current]) {
  final ids = warehouses.whereType<Map>().map((w) => w['id']).toList();
  if (current != null && ids.contains(current)) return current;
  return ids.isNotEmpty ? ids.first : null;
}

/// Aviso que acompaña a un selector deshabilitado por falta de almacenes.
class SgaNoWarehouseNotice extends StatelessWidget {
  const SgaNoWarehouseNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              kSgaNoWarehouseMessage,
              style: TextStyle(fontSize: 12, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
