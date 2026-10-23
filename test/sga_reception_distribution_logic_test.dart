/// Tests unitarios para [SgaReceptionDistributionLogic].
///
/// Cubre: parseo de la respuesta de líneas pendientes, cálculo de cantidad
/// pendiente, extracción de ids (slot/almacén/centro de coste), payload de
/// distribución, validación de cantidad y extracción de mensajes de error.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_reception_distribution_logic.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // parseLines
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.parseLines', () {
    test('convierte una lista plana de Maps', () {
      final result = SgaReceptionDistributionLogic.parseLines([
        {'id': 1},
        {'id': 2},
      ]);
      expect(result.length, 2);
      expect(result[0]['id'], 1);
    });

    test('convierte una respuesta envuelta en {"data": [...]}', () {
      final result = SgaReceptionDistributionLogic.parseLines({
        'data': [
          {'id': 5},
        ],
      });
      expect(result.length, 1);
      expect(result[0]['id'], 5);
    });

    test('ignora elementos que no son Map dentro de la lista', () {
      final result = SgaReceptionDistributionLogic.parseLines([
        {'id': 1},
        'basura',
        42,
      ]);
      expect(result.length, 1);
    });

    test('devuelve lista vacía para entradas inesperadas', () {
      expect(SgaReceptionDistributionLogic.parseLines(null), isEmpty);
      expect(SgaReceptionDistributionLogic.parseLines('texto'), isEmpty);
      expect(SgaReceptionDistributionLogic.parseLines({'foo': 'bar'}), isEmpty);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // pendingToDistribute
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.pendingToDistribute', () {
    test('usa pending_to_distribute cuando viene informado', () {
      final line = {
        'pending_to_distribute': 11,
        'quantity_validated': 20,
        'distributed_quantity': 5,
      };
      expect(SgaReceptionDistributionLogic.pendingToDistribute(line), 11);
    });

    test('lo recalcula si pending_to_distribute no viene', () {
      final line = {'quantity_validated': 20, 'distributed_quantity': 5};
      expect(SgaReceptionDistributionLogic.pendingToDistribute(line), 15);
    });

    test('nunca devuelve negativo aunque distributed supere el total', () {
      final line = {'quantity_validated': 5, 'distributed_quantity': 8};
      expect(SgaReceptionDistributionLogic.pendingToDistribute(line), 0);
    });

    test('acepta valores como strings numéricos', () {
      final line = {'quantity_validated': '20', 'distributed_quantity': '5'};
      expect(SgaReceptionDistributionLogic.pendingToDistribute(line), 15);
    });

    test('descuenta lo devuelto a proveedor al recalcular', () {
      final line = {
        'quantity_validated': 20,
        'distributed_quantity': 5,
        'returned_quantity': 4,
      };
      expect(SgaReceptionDistributionLogic.pendingToDistribute(line), 11);
    });

    test('descuenta lo enviado por cross docking al recalcular', () {
      final line = {
        'quantity_validated': 20,
        'distributed_quantity': 5,
        'returned_quantity': 4,
        'crossdocked_quantity': 6,
      };
      expect(SgaReceptionDistributionLogic.pendingToDistribute(line), 5);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // isFullyDistributed
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.isFullyDistributed', () {
    test('true cuando no queda pendiente', () {
      expect(
          SgaReceptionDistributionLogic.isFullyDistributed(
              {'quantity_validated': 5, 'distributed_quantity': 5}),
          isTrue);
    });

    test('false cuando queda pendiente', () {
      expect(
          SgaReceptionDistributionLogic.isFullyDistributed(
              {'quantity_validated': 5, 'distributed_quantity': 2}),
          isFalse);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // currentSlotId / warehouseId / costCenter
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.currentSlotId', () {
    test('extrae el id del slot común', () {
      expect(
          SgaReceptionDistributionLogic.currentSlotId({
            'slot': {'id': 3, 'code': 'REC-01'}
          }),
          3);
    });

    test('devuelve null si no hay slot', () {
      expect(SgaReceptionDistributionLogic.currentSlotId({}), isNull);
    });
  });

  group('SgaReceptionDistributionLogic.warehouseId', () {
    test('extrae el id del almacén desde reception.warehouse', () {
      final line = {
        'reception': {
          'warehouse': {'id': 7, 'name': 'Almacén Central'}
        }
      };
      expect(SgaReceptionDistributionLogic.warehouseId(line), 7);
    });

    test('devuelve null si falta reception o warehouse', () {
      expect(SgaReceptionDistributionLogic.warehouseId({}), isNull);
      expect(
          SgaReceptionDistributionLogic.warehouseId({'reception': {}}), isNull);
    });
  });

  group('SgaReceptionDistributionLogic.costCenter', () {
    test('extrae y limpia el centro de coste', () {
      expect(
          SgaReceptionDistributionLogic.costCenter({'cost_center': ' 1234 '}),
          '1234');
    });

    test('devuelve cadena vacía si no hay centro de coste', () {
      expect(SgaReceptionDistributionLogic.costCenter({}), '');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // buildDistributePayload
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.buildDistributePayload', () {
    test('incluye observations cuando no está vacío', () {
      final payload = SgaReceptionDistributionLogic.buildDistributePayload(
        toSlotId: 12,
        quantity: 4,
        observations: '  ok  ',
      );
      expect(payload['to_slot_id'], 12);
      expect(payload['quantity'], 4);
      expect(payload['observations'], 'ok');
    });

    test('omite observations cuando es null o vacío', () {
      final payload = SgaReceptionDistributionLogic.buildDistributePayload(
        toSlotId: 12,
        quantity: 4,
      );
      expect(payload.containsKey('observations'), isFalse);

      final payload2 = SgaReceptionDistributionLogic.buildDistributePayload(
        toSlotId: 12,
        quantity: 4,
        observations: '   ',
      );
      expect(payload2.containsKey('observations'), isFalse);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // validateQuantity
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.validateQuantity', () {
    test('número inválido', () {
      expect(SgaReceptionDistributionLogic.validateQuantity('abc', 10),
          'Número inválido');
    });

    test('cero o negativo es rechazado', () {
      expect(SgaReceptionDistributionLogic.validateQuantity('0', 10),
          'La cantidad debe ser mayor a 0');
      expect(SgaReceptionDistributionLogic.validateQuantity('-3', 10),
          'La cantidad debe ser mayor a 0');
    });

    test('cantidad mayor a lo pendiente es rechazada', () {
      expect(SgaReceptionDistributionLogic.validateQuantity('15', 10),
          'La cantidad excede lo pendiente de distribuir (10)');
    });

    test('cantidad válida no devuelve error', () {
      expect(SgaReceptionDistributionLogic.validateQuantity('4', 10), isNull);
    });

    test('cantidad igual al pendiente es válida', () {
      expect(SgaReceptionDistributionLogic.validateQuantity('10', 10), isNull);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // parseSuggestedSlot
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.parseSuggestedSlot', () {
    test('devuelve el slot cuando hay sugerencia', () {
      final res = {
        'success': true,
        'data': {
          'slot': {'id': 7, 'code': 'ACN000013'},
          'reason': 'same_article',
          'last_used_at': '2026-09-28T10:15:00Z',
        },
      };
      expect(SgaReceptionDistributionLogic.parseSuggestedSlot(res),
          {'id': 7, 'code': 'ACN000013'});
    });

    test('null cuando data es null', () {
      expect(
          SgaReceptionDistributionLogic.parseSuggestedSlot(
              {'success': true, 'data': null}),
          isNull);
    });

    test('null si el slot no trae id o la respuesta no es un Map', () {
      expect(
          SgaReceptionDistributionLogic.parseSuggestedSlot({
            'data': {
              'slot': {'code': 'X'}
            }
          }),
          isNull);
      expect(SgaReceptionDistributionLogic.parseSuggestedSlot([]), isNull);
      expect(SgaReceptionDistributionLogic.parseSuggestedSlot(null), isNull);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // extractErrorMessage
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.extractErrorMessage', () {
    test('errors como Map con lista de mensajes', () {
      final body = {
        'errors': {
          'to_slot_id': [
            'El slot destino debe ser distinto al slot común actual.'
          ]
        }
      };
      expect(SgaReceptionDistributionLogic.extractErrorMessage(body),
          'El slot destino debe ser distinto al slot común actual.');
    });

    test('errors como string', () {
      final body = {'errors': 'Cantidad inválida'};
      expect(SgaReceptionDistributionLogic.extractErrorMessage(body),
          'Cantidad inválida');
    });

    test('usa message cuando no hay errors', () {
      final body = {'message': 'Error genérico'};
      expect(SgaReceptionDistributionLogic.extractErrorMessage(body),
          'Error genérico');
    });

    test('devuelve mensaje genérico si no reconoce la forma', () {
      expect(SgaReceptionDistributionLogic.extractErrorMessage(null),
          'Error desconocido');
      expect(SgaReceptionDistributionLogic.extractErrorMessage('texto plano'),
          'texto plano');
      expect(SgaReceptionDistributionLogic.extractErrorMessage({}),
          'Error desconocido');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // SPEC-078: punto B
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaReceptionDistributionLogic.parseOtherWarehouses', () {
    test('extrae los tres grupos de data y descarta items sin almacén', () {
      final res = {
        'success': true,
        'data': {
          'needs': [
            {
              'warehouse': {'id': 2, 'name': 'B'},
              'suggested_qty': 5
            },
            {'warehouse': null},
          ],
          'attended': [
            {
              'warehouse': {'id': 3, 'name': 'C'},
              'in_transit': 4
            }
          ],
        },
      };
      final parsed = SgaReceptionDistributionLogic.parseOtherWarehouses(res);
      expect(parsed['needs']!.length, 1);
      expect(parsed['needs']!.first['warehouse']['id'], 2);
      expect(parsed['attended']!.length, 1);
      expect(parsed['others'], isEmpty);
    });

    test('respuesta inválida devuelve grupos vacíos', () {
      final parsed = SgaReceptionDistributionLogic.parseOtherWarehouses(null);
      expect(parsed['needs'], isEmpty);
      expect(parsed['attended'], isEmpty);
      expect(parsed['others'], isEmpty);
    });
  });

  group('SgaReceptionDistributionLogic.suggestedCrossdockQty', () {
    test('limita la sugerida a lo pendiente (entero hacia abajo)', () {
      expect(
          SgaReceptionDistributionLogic.suggestedCrossdockQty(
              {'suggested_qty': 17}, 7.5),
          7);
    });

    test('devuelve la sugerida si cabe en lo pendiente', () {
      expect(
          SgaReceptionDistributionLogic.suggestedCrossdockQty(
              {'suggested_qty': '3'}, 10),
          3);
    });

    test('0 si no hay sugerida o es negativa', () {
      expect(SgaReceptionDistributionLogic.suggestedCrossdockQty({}, 10), 0);
      expect(
          SgaReceptionDistributionLogic.suggestedCrossdockQty(
              {'suggested_qty': -2}, 10),
          0);
    });
  });

  group('SgaReceptionDistributionLogic.orderDestinationWarehouses', () {
    test('pone primero los de needs y excluye el de la recepción', () {
      final ordered = SgaReceptionDistributionLogic.orderDestinationWarehouses(
        warehouses: [
          {'id': 1, 'name': 'Recepción'},
          {'id': 2, 'name': 'B'},
          {'id': 3, 'name': 'C'},
          {'id': 4, 'name': 'D'},
        ],
        needs: [
          {
            'warehouse': {'id': 4}
          },
          {
            'warehouse': {'id': 3}
          },
        ],
        excludeWarehouseId: 1,
      );
      expect(ordered.map((w) => w['id']).toList(), [4, 3, 2]);
    });
  });

  group('SgaReceptionDistributionLogic.buildCrossdockPayload', () {
    test('incluye obligatorios, group_uuid, qr_confirmed y plazo', () {
      final payload = SgaReceptionDistributionLogic.buildCrossdockPayload(
        warehouseToId: 2,
        stagingSlotId: 9,
        quantity: 3,
        datetime: '2026-10-21 10:30',
        groupUuid: ' u-1 ',
        confirmDays: 3,
        vehiclePlate: '  ',
        observations: '',
      );
      expect(payload, {
        'id_warehouse_to': 2,
        'staging_slot_id': 9,
        'quantity': 3,
        'datetime': '2026-10-21 10:30',
        'group_uuid': 'u-1',
        'qr_confirmed': '1',
        'confirm_days': 3,
      });
    });

    test('incluye matrícula, observaciones y datos de impresión', () {
      final payload = SgaReceptionDistributionLogic.buildCrossdockPayload(
        warehouseToId: 2,
        stagingSlotId: 9,
        quantity: 3,
        datetime: '2026-10-21 10:30',
        groupUuid: 'abc',
        confirmDays: 5,
        vehiclePlate: ' 1234ABC ',
        observations: ' nota ',
        printedAt: '2026-10-21 10:25',
        printCopies: 2,
      );
      expect(payload['vehicle_plate'], '1234ABC');
      expect(payload['observations'], 'nota');
      expect(payload['group_uuid'], 'abc');
      expect(payload['confirm_days'], 5);
      expect(payload['printed_at'], '2026-10-21 10:25');
      expect(payload['print_copies'], 2);
    });

    test('omite print_copies inválido y printed_at vacío', () {
      final payload = SgaReceptionDistributionLogic.buildCrossdockPayload(
        warehouseToId: 2,
        stagingSlotId: 9,
        quantity: 3,
        datetime: '2026-10-21 10:30',
        groupUuid: 'abc',
        confirmDays: 3,
        printedAt: ' ',
        printCopies: 0,
      );
      expect(payload.containsKey('printed_at'), isFalse);
      expect(payload.containsKey('print_copies'), isFalse);
    });
  });

  group('SgaReceptionDistributionLogic.buildCrossdockRenderPayload', () {
    test('primera impresión: sin group_uuid y con la línea de recepción', () {
      final payload =
          SgaReceptionDistributionLogic.buildCrossdockRenderPayload(
        warehouseToId: '2',
        receptionLineId: 77,
        quantity: 4,
        datetime: '2026-10-21 10:30',
        confirmDays: 3,
        vehiclePlate: ' 1234ABC ',
        observations: ' ',
      );
      expect(payload, {
        'id_warehouse_to': '2',
        'vehicle_plate': '1234ABC',
        'datetime': '2026-10-21 10:30',
        'observations': '',
        'confirm_days': 3,
        'articles': [
          {'reception_line_id': 77, 'quantity': 4},
        ],
      });
    });

    test('reimpresión: reutiliza el group_uuid reservado', () {
      final payload =
          SgaReceptionDistributionLogic.buildCrossdockRenderPayload(
        warehouseToId: 2,
        receptionLineId: 77,
        quantity: 4,
        datetime: '2026-10-21 10:30',
        confirmDays: 7,
        groupUuid: 'u-1',
      );
      expect(payload['group_uuid'], 'u-1');
      expect(payload['confirm_days'], 7);
    });
  });

  group('SgaReceptionDistributionLogic.validateConfirmDays', () {
    test('acepta enteros de 1 a 365', () {
      expect(SgaReceptionDistributionLogic.validateConfirmDays('1'), isNull);
      expect(SgaReceptionDistributionLogic.validateConfirmDays(' 3 '), isNull);
      expect(SgaReceptionDistributionLogic.validateConfirmDays('365'), isNull);
    });

    test('rechaza vacío, decimales, 0 y más de 365', () {
      expect(SgaReceptionDistributionLogic.validateConfirmDays(''), isNotNull);
      expect(
          SgaReceptionDistributionLogic.validateConfirmDays('2.5'), isNotNull);
      expect(SgaReceptionDistributionLogic.validateConfirmDays('0'), isNotNull);
      expect(
          SgaReceptionDistributionLogic.validateConfirmDays('366'), isNotNull);
    });
  });

  group('SgaReceptionDistributionLogic.crossdockSnapshotChanged', () {
    Map<String, String> snap({
      dynamic wh = 2,
      String qty = '4',
      String dt = '2026-10-21 10:30',
      String days = '3',
      String? plate = '1234ABC',
      String? obs = '',
    }) =>
        SgaReceptionDistributionLogic.crossdockPrintSnapshot(
          warehouseToId: wh,
          quantity: qty,
          datetime: dt,
          confirmDays: days,
          vehiclePlate: plate,
          observations: obs,
        );

    test('sin impresión previa no hay cambios', () {
      expect(
          SgaReceptionDistributionLogic.crossdockSnapshotChanged(null, snap()),
          isFalse);
    });

    test('mismos datos (normalizados) no cuentan como cambio', () {
      expect(
          SgaReceptionDistributionLogic.crossdockSnapshotChanged(
              snap(), snap(wh: '2', plate: ' 1234ABC ', qty: ' 4')),
          isFalse);
    });

    test('detecta cambios en destino, cantidad, matrícula, fecha y plazo', () {
      final printed = snap();
      for (final current in [
        snap(wh: 3),
        snap(qty: '5'),
        snap(plate: 'XYZ'),
        snap(dt: '2026-10-22 10:30'),
        snap(days: '5'),
        snap(obs: 'otra'),
      ]) {
        expect(
            SgaReceptionDistributionLogic.crossdockSnapshotChanged(
                printed, current),
            isTrue);
      }
    });
  });

  group('SgaReceptionDistributionLogic.parseRenderGroupUuid', () {
    test('extrae data.group_uuid de labels/qr/render', () {
      expect(
          SgaReceptionDistributionLogic.parseRenderGroupUuid({
            'success': true,
            'data': {'html': '<html></html>', 'group_uuid': 'g-9'}
          }),
          'g-9');
      expect(
          SgaReceptionDistributionLogic.parseRenderGroupUuid({'data': {}}), '');
    });
  });

  group('SgaReceptionDistributionLogic overdue (traslados vencidos)', () {
    final item = <String, dynamic>{
      'warehouse': {'id': 4, 'name': 'D'},
      'overdue_qty': 6,
      'overdue_transfers': [
        {
          'id': 1,
          'group_uuid': 'g-1',
          'quantity': 4,
          'transfer_date': '2026-10-15 09:00:00',
          'confirm_deadline_at': '2026-10-18 09:00:00',
        },
        {
          'id': 2,
          'group_uuid': 'g-2',
          'quantity': 2,
          'transfer_date': '2026-10-14 08:30:00',
          'confirm_deadline_at': '2026-10-17 08:30:00',
        },
        'basura',
      ],
    };

    test('parseOverdueTransfers descarta lo que no es Map', () {
      final list = SgaReceptionDistributionLogic.parseOverdueTransfers(item);
      expect(list.length, 2);
      expect(list.first['group_uuid'], 'g-1');
      expect(
          SgaReceptionDistributionLogic.parseOverdueTransfers(
              {'overdue_transfers': null}),
          isEmpty);
    });

    test('overdueQty usa overdue_qty o suma las cantidades', () {
      expect(SgaReceptionDistributionLogic.overdueQty(item), 6);
      final noQty = Map<String, dynamic>.from(item)..remove('overdue_qty');
      expect(SgaReceptionDistributionLogic.overdueQty(noQty), 6);
    });

    test('overdueWarning usa la salida más antigua y el primer vencimiento',
        () {
      expect(SgaReceptionDistributionLogic.overdueWarning(item),
          'Traslado sin confirmar desde 14/10 · vencido el 17/10 08:30 (6 uds)');
    });

    test('overdueWarning vacío sin traslados vencidos', () {
      expect(
          SgaReceptionDistributionLogic.overdueWarning(
              {'overdue_transfers': []}),
          '');
      expect(SgaReceptionDistributionLogic.overdueWarning({}), '');
    });

    test('parseOtherWarehouses conserva overdue_transfers en needs', () {
      final parsed = SgaReceptionDistributionLogic.parseOtherWarehouses({
        'data': {
          'needs': [item],
        }
      });
      expect(
          SgaReceptionDistributionLogic.overdueQty(parsed['needs']!.first), 6);
    });
  });

  group('SgaReceptionDistributionLogic.validateCrossdockQuantity', () {
    test('acepta enteros dentro de lo pendiente', () {
      expect(SgaReceptionDistributionLogic.validateCrossdockQuantity('3', 5),
          null);
      expect(SgaReceptionDistributionLogic.validateCrossdockQuantity('5', 5),
          null);
    });

    test('rechaza decimales', () {
      expect(SgaReceptionDistributionLogic.validateCrossdockQuantity('2.5', 5),
          contains('entero'));
    });

    test('rechaza 0, negativos, no numéricos y lo que excede', () {
      expect(SgaReceptionDistributionLogic.validateCrossdockQuantity('0', 5),
          isNotNull);
      expect(SgaReceptionDistributionLogic.validateCrossdockQuantity('-1', 5),
          isNotNull);
      expect(SgaReceptionDistributionLogic.validateCrossdockQuantity('abc', 5),
          'Número inválido');
      expect(SgaReceptionDistributionLogic.validateCrossdockQuantity('6', 5),
          contains('excede'));
    });
  });

  group('SgaReceptionDistributionLogic.parseCrossdockGroupUuid', () {
    test('extrae data.group_uuid', () {
      expect(
          SgaReceptionDistributionLogic.parseCrossdockGroupUuid({
            'success': true,
            'data': {'group_uuid': 'u-1'}
          }),
          'u-1');
      expect(SgaReceptionDistributionLogic.parseCrossdockGroupUuid(null), '');
    });
  });

  group('SgaReceptionDistributionLogic.formatDateTime', () {
    test('formatea yyyy-MM-dd HH:mm', () {
      expect(
          SgaReceptionDistributionLogic.formatDateTime(
              DateTime(2026, 3, 4, 7, 5)),
          '2026-03-04 07:05');
    });
  });
}
