/// Tests unitarios para [SgaDirectConsumptionLogic].
///
/// Cubre: SKU para mostrar, CECO (trim/etiqueta/filtro), duplicados por
/// slot/lote, validación de cantidad y envío, construcción del payload,
/// clasificación de la respuesta y parseo de errores.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_direct_consumption_logic.dart';

SgaConsumptionLine _article({int id = 87, int slot = 314, num qty = 3}) =>
    SgaConsumptionLine(
      isKit: false,
      itemId: id,
      itemName: 'Bolsa',
      itemCode: '000000000001214591',
      slotId: slot,
      slotCode: 'A-01',
      available: 48,
      quantity: qty,
    );

SgaConsumptionLine _kit({String lot = '', num qty = 1}) => SgaConsumptionLine(
      isKit: true,
      itemId: 12,
      itemName: 'Kit de baldeo',
      itemCode: '0000000045',
      slotId: 209,
      slotCode: 'B-02',
      lotCostCenter: lot,
      available: 4,
      quantity: qty,
    );

void main() {
  group('displaySku', () {
    test('quita ceros a la izquierda', () {
      expect(SgaDirectConsumptionLogic.displaySku('000000000001214591'),
          '1214591');
    });
    test('null/vacío → vacío', () {
      expect(SgaDirectConsumptionLogic.displaySku(null), '');
      expect(SgaDirectConsumptionLogic.displaySku(''), '');
    });
    test('todo ceros → "0"', () {
      expect(SgaDirectConsumptionLogic.displaySku('0000'), '0');
    });
  });

  group('CECO', () {
    final ceco = {'KOSTL': 'L224CUBO   ', 'KTEXT': 'CUBOS'};
    test('cecoCode aplica trim', () {
      expect(SgaDirectConsumptionLogic.cecoCode(ceco), 'L224CUBO');
    });
    test('cecoLabel = KOSTL — KTEXT', () {
      expect(SgaDirectConsumptionLogic.cecoLabel(ceco), 'L224CUBO — CUBOS');
    });
    test('filterCecos por código o texto, sin distinguir mayúsculas', () {
      final list = [
        ceco,
        {'KOSTL': 'L228C01', 'KTEXT': 'TALLER'}
      ];
      expect(SgaDirectConsumptionLogic.filterCecos(list, 'cubo'), [ceco]);
      expect(SgaDirectConsumptionLogic.filterCecos(list, 'l228').length, 1);
      expect(SgaDirectConsumptionLogic.filterCecos(list, '').length, 2);
    });
  });

  group('isDuplicate', () {
    test('mismo artículo y slot → duplicado', () {
      expect(
          SgaDirectConsumptionLogic.isDuplicate([_article()], _article(qty: 1)),
          isTrue);
    });
    test('mismo artículo en otro slot → no duplicado', () {
      expect(
          SgaDirectConsumptionLogic.isDuplicate(
              [_article()], _article(slot: 999)),
          isFalse);
    });
    test('mismo kit y slot pero distinto lote → no duplicado', () {
      expect(
          SgaDirectConsumptionLogic.isDuplicate(
              [_kit(lot: '')], _kit(lot: 'L224CUBO')),
          isFalse);
    });
    test('mismo kit, slot y lote → duplicado', () {
      expect(
          SgaDirectConsumptionLogic.isDuplicate(
              [_kit(lot: 'L224CUBO')], _kit(lot: 'L224CUBO')),
          isTrue);
    });
  });

  group('isValidQuantity', () {
    test('0 o negativo → false', () {
      expect(SgaDirectConsumptionLogic.isValidQuantity(0, 10), isFalse);
      expect(SgaDirectConsumptionLogic.isValidQuantity(-1, 10), isFalse);
    });
    test('> disponible → false', () {
      expect(SgaDirectConsumptionLogic.isValidQuantity(11, 10), isFalse);
    });
    test('igual al disponible y decimales → true', () {
      expect(SgaDirectConsumptionLogic.isValidQuantity(10, 10), isTrue);
      expect(SgaDirectConsumptionLogic.isValidQuantity(0.5, 10), isTrue);
    });
  });

  group('canSubmit', () {
    test('almacén + OT + línea → true', () {
      expect(
          SgaDirectConsumptionLogic.canSubmit(
              warehouseId: 1,
              sapOrderAufnr: '4500123',
              costCenter: null,
              lines: [_article()]),
          isTrue);
    });
    test('OT y CECO a la vez → false', () {
      expect(
          SgaDirectConsumptionLogic.canSubmit(
              warehouseId: 1,
              sapOrderAufnr: '4500123',
              costCenter: 'L224CUBO',
              lines: [_article()]),
          isFalse);
    });
    test('sin imputación → false', () {
      expect(
          SgaDirectConsumptionLogic.canSubmit(
              warehouseId: 1,
              sapOrderAufnr: null,
              costCenter: '  ',
              lines: [_article()]),
          isFalse);
    });
    test('sin líneas o sin almacén → false', () {
      expect(
          SgaDirectConsumptionLogic.canSubmit(
              warehouseId: 1,
              sapOrderAufnr: null,
              costCenter: 'L224CUBO',
              lines: []),
          isFalse);
      expect(
          SgaDirectConsumptionLogic.canSubmit(
              warehouseId: null,
              sapOrderAufnr: null,
              costCenter: 'L224CUBO',
              lines: [_article()]),
          isFalse);
    });
    test('línea que excede stock → false', () {
      expect(
          SgaDirectConsumptionLogic.canSubmit(
              warehouseId: 1,
              sapOrderAufnr: null,
              costCenter: 'L224CUBO',
              lines: [_article(qty: 100)]),
          isFalse);
    });
  });

  group('buildPayload', () {
    test('CECO: incluye cost_center y no sap_orden_aufnr', () {
      final p = SgaDirectConsumptionLogic.buildPayload(
        warehouseId: 1,
        imputationType: SgaImputationType.costCenter,
        sapOrderAufnr: '4500123',
        costCenter: ' L224CUBO ',
        observations: '  Consumo taller ',
        lines: [_article(), _kit()],
      );
      expect(p['warehouse_from_id'], 1);
      expect(p['cost_center'], 'L224CUBO');
      expect(p.containsKey('sap_orden_aufnr'), isFalse);
      expect(p['observations'], 'Consumo taller');
      final lines = p['lines'] as List;
      expect(lines[0], {
        'line_type': 'article',
        'article_id': 87,
        'slot_id': 314,
        'quantity': 3,
      });
      expect(lines[1], {
        'line_type': 'kit',
        'kit_id': 12,
        'cost_center': '',
        'slot_id': 209,
        'quantity': 1,
      });
    });
    test('OT: incluye sap_orden_aufnr y omite observaciones vacías', () {
      final p = SgaDirectConsumptionLogic.buildPayload(
        warehouseId: 1,
        imputationType: SgaImputationType.order,
        sapOrderAufnr: '4500123',
        costCenter: null,
        observations: '',
        lines: [_article()],
      );
      expect(p['sap_orden_aufnr'], '4500123');
      expect(p.containsKey('cost_center'), isFalse);
      expect(p.containsKey('observations'), isFalse);
    });
    test('el SKU nunca se recorta en el payload (no se envía)', () {
      final json = _article().toJson();
      expect(json.values.contains('1214591'), isFalse);
    });
  });

  group('parseSuccess', () {
    test('consumo completo', () {
      final r = SgaDirectConsumptionLogic.parseSuccess({
        'success': true,
        'partial': false,
        'failed_lines': [],
        'data': 'Orden completada correctamente.',
        'order': {'code': 'INT-2026-4F2A9C'},
      });
      expect(r.partial, isFalse);
      expect(r.orderCode, 'INT-2026-4F2A9C');
      expect(r.failedLines, isEmpty);
    });
    test('consumo parcial con failed_lines', () {
      final r = SgaDirectConsumptionLogic.parseSuccess({
        'success': true,
        'partial': true,
        'failed_lines': [
          {'line_id': 4822, 'matnr': '1214591', 'reason': 'Material bloqueado'}
        ],
        'order': {'code': 'INT-1'},
      });
      expect(r.partial, isTrue);
      expect(r.failedLines.single['reason'], 'Material bloqueado');
    });
    test('cuerpo no mapa → valores vacíos', () {
      final r = SgaDirectConsumptionLogic.parseSuccess(null);
      expect(r.partial, isFalse);
      expect(r.orderCode, '');
    });
  });

  group('parseErrors', () {
    test('string de negocio', () {
      expect(
          SgaDirectConsumptionLogic.parseErrors(
              'Indique una orden de trabajo SAP o un centro de coste, no ambos.'),
          'Indique una orden de trabajo SAP o un centro de coste, no ambos.');
    });
    test('mapa de validación Laravel', () {
      expect(
          SgaDirectConsumptionLogic.parseErrors({
            'lines.0.slot_id': ['The lines.0.slot_id field is required.'],
            'warehouse_from_id': ['Required.'],
          }),
          'The lines.0.slot_id field is required.\nRequired.');
    });
    test('null → Error desconocido', () {
      expect(SgaDirectConsumptionLogic.parseErrors(null), 'Error desconocido');
    });
  });

  group('decodeErrorBody', () {
    test('bytes UTF-8', () {
      final bytes = utf8.encode(
          '{"success":false,"errors":"No hay stock suficiente en el slot #314."}');
      expect(SgaDirectConsumptionLogic.decodeErrorBody(bytes)?['errors'],
          'No hay stock suficiente en el slot #314.');
    });
    test('string JSON', () {
      expect(
          SgaDirectConsumptionLogic.decodeErrorBody(
              '{"success":true}')?['success'],
          isTrue);
    });
    test('no JSON → null', () {
      expect(SgaDirectConsumptionLogic.decodeErrorBody('<html>'), isNull);
      expect(SgaDirectConsumptionLogic.decodeErrorBody(null), isNull);
    });
  });

  group('parsePermissions', () {
    test('direct_consumption true con almacenes', () {
      final p = SgaDirectConsumptionLogic.parsePermissions({
        'success': true,
        'data': {
          'direct_consumption': true,
          'direct_consumption_warehouse_ids': [1, 4],
        },
      });
      expect(p.canConsume, isTrue);
      expect(p.warehouseIds, {1, 4});
      expect(p.isUsable, isTrue);
    });
    test('ids como string también se aceptan', () {
      final p = SgaDirectConsumptionLogic.parsePermissions({
        'data': {
          'direct_consumption': true,
          'direct_consumption_warehouse_ids': ['1', 'x'],
        },
      });
      expect(p.warehouseIds, {1});
    });
    test('direct_consumption false → sin permiso', () {
      final p = SgaDirectConsumptionLogic.parsePermissions({
        'data': {
          'direct_consumption': false,
          'direct_consumption_warehouse_ids': [1],
        },
      });
      expect(p.canConsume, isFalse);
      expect(p.isUsable, isFalse);
    });
    test('true sin almacenes → no usable', () {
      final p = SgaDirectConsumptionLogic.parsePermissions({
        'data': {'direct_consumption': true},
      });
      expect(p.canConsume, isTrue);
      expect(p.isUsable, isFalse);
    });
    test('respuesta inesperada → sin permiso', () {
      expect(SgaDirectConsumptionLogic.parsePermissions([]).isUsable, isFalse);
      expect(
          SgaDirectConsumptionLogic.parsePermissions(null).isUsable, isFalse);
    });
  });

  group('filterAllowedWarehouses', () {
    final warehouses = [
      {'id': 1, 'name': 'Central'},
      {'id': 2, 'name': 'Sur'},
      {'id': 4, 'name': 'Norte'},
    ];
    test('deja solo los permitidos', () {
      final r =
          SgaDirectConsumptionLogic.filterAllowedWarehouses(warehouses, {1, 4});
      expect(r.map((w) => (w as Map)['id']), [1, 4]);
    });
    test('sin permitidos → vacío', () {
      expect(SgaDirectConsumptionLogic.filterAllowedWarehouses(warehouses, {}),
          isEmpty);
    });
  });

  group('matchScannedItem', () {
    final items = [
      {'id': 393, 'sku_code': '000000000001214591', 'short_desc': 'Cubo'},
      {'id': 13973, 'sku_code': '000000000000500100', 'short_desc': 'Tapa'},
    ];

    test('etiqueta SGA articleId|nPedido|KOSTL → por id', () {
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(
              items, '13973|4500012345|L224CUBO')?['short_desc'],
          'Tapa');
    });

    test('etiqueta SGA con SKU en el primer segmento', () {
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(
              items, '000000000001214591|—')?['id'],
          393);
    });

    test('SKU suelto con o sin ceros a la izquierda', () {
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(items, '1214591')?['id'],
          393);
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(
              items, '000000000000500100')?['id'],
          13973);
    });

    test('JSON con article_id o sku_code', () {
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(
              items, '{"article_id": 393}')?['short_desc'],
          'Cubo');
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(
              items, '{"sku_code": "500100"}')?['id'],
          13973);
    });

    test('null si no casa o viene vacío', () {
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(items, '999|x'), isNull);
      expect(
          SgaDirectConsumptionLogic.matchScannedItem(items, 'EAN123'), isNull);
      expect(SgaDirectConsumptionLogic.matchScannedItem(items, '  '), isNull);
    });
  });

  group('datos de OT y CECO en el paso Imputación', () {
    test('orderDetails lista todos los datos de la OT', () {
      final d = SgaDirectConsumptionLogic.orderDetails({
        'aufnr': '000501091257',
        'auart': 'ZL01',
        'ilart': 'L10',
        'ilatx': 'Preventivo Sistemático',
        'ktext': 'Rev. anual detector de gases 1 C.N.Pino',
        'equnr': 'L0140200100',
        'eqktx': 'Comp. c/lateral  1105',
        'gstrp': '2025-01-11',
      });
      expect(d.map((e) => '${e.key}=${e.value}').toList(), [
        'Tipo de orden (AUART)=ZL01',
        'Tipo de actividad (ILART)=L10 · Preventivo Sistemático',
        'Equipo (EQUNR)=L0140200100',
        'Descripción equipo (EQKTX)=Comp. c/lateral 1105',
        'Fecha inicio (GSTRP)=11/01/2025',
      ]);
    });

    test('cecoDetails: larga si difiere, KOKRS y validez real', () {
      final d = SgaDirectConsumptionLogic.cecoDetails({
        'KOSTL': 'L22424SE',
        'KOKRS': 'NODO',
        'DATBI': '9999-12-31',
        'KTEXT': 'CONTENED.2400 LT.SEL',
        'LTEXT': 'CONTENEDORES 2400 LT. SELECTIVA',
      });
      expect(d.map((e) => '${e.key}=${e.value}').toList(), [
        'Descripción larga (LTEXT)=CONTENEDORES 2400 LT. SELECTIVA',
        'Área de controlling (KOKRS)=NODO',
      ]);
    });

    test('cecoDetails muestra la fecha fin si no es 9999', () {
      final d = SgaDirectConsumptionLogic.cecoDetails({
        'KTEXT': 'X',
        'LTEXT': 'X',
        'DATBI': '2026-12-31',
      });
      expect(d.single.value, '31/12/2026');
    });
  });
}
