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
          SgaReceptionDistributionLogic.currentSlotId(
              {'slot': {'id': 3, 'code': 'REC-01'}}),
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
          SgaReceptionDistributionLogic.warehouseId({'reception': {}}),
          isNull);
    });
  });

  group('SgaReceptionDistributionLogic.costCenter', () {
    test('extrae y limpia el centro de coste', () {
      expect(SgaReceptionDistributionLogic.costCenter({'cost_center': ' 1234 '}),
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
          'to_slot_id': ['El slot destino debe ser distinto al slot común actual.']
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
}
