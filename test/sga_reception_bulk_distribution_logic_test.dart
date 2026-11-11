/// Tests unitarios para [SgaReceptionBulkDistributionLogic]: selección,
/// filas iniciales, validación y payloads de guardar en slot / trasladar en
/// lote.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_reception_bulk_distribution_logic.dart';

Map<String, dynamic> _line(int id,
    {num validated = 10,
    num distributed = 0,
    int warehouseId = 1,
    List? preferred}) {
  return {
    'id': id,
    'quantity_validated': validated,
    'distributed_quantity': distributed,
    'reception': {
      'warehouse_id': warehouseId,
      'warehouse': {'id': warehouseId, 'name': 'Central'},
    },
    if (preferred != null) 'preferred_slots': preferred,
  };
}

void main() {
  group('isSelectable', () {
    test('con pendiente se puede seleccionar', () {
      expect(SgaReceptionBulkDistributionLogic.isSelectable(_line(1)), isTrue);
    });

    test('sin pendiente no', () {
      expect(
          SgaReceptionBulkDistributionLogic.isSelectable(
              _line(1, validated: 5, distributed: 5)),
          isFalse);
    });
  });

  group('sameWarehouse', () {
    test('vacío → false', () {
      expect(SgaReceptionBulkDistributionLogic.sameWarehouse([]), isFalse);
    });

    test('todas del mismo almacén → true', () {
      expect(
          SgaReceptionBulkDistributionLogic.sameWarehouse([_line(1), _line(2)]),
          isTrue);
    });

    test('almacenes distintos → false', () {
      expect(
          SgaReceptionBulkDistributionLogic.sameWarehouse(
              [_line(1), _line(2, warehouseId: 2)]),
          isFalse);
    });
  });

  group('buildRows', () {
    test('precarga la primera preferente y la cantidad pendiente', () {
      final rows = SgaReceptionBulkDistributionLogic.buildRows([
        _line(1, preferred: [
          {'id': 50, 'code': 'A-01', 'is_main': true},
        ]),
        _line(2, validated: 4, distributed: 1),
      ], false);

      expect(rows[0].slot?['id'], 50);
      expect(rows[0].suggested, isTrue);
      expect(rows[0].quantity, '10');
      expect(rows[1].slot, isNull);
      expect(rows[1].quantity, '3');
    });

    test('en traslado la cantidad se redondea hacia abajo', () {
      final rows = SgaReceptionBulkDistributionLogic.buildRows(
          [_line(1, validated: 2.5)], true);
      expect(rows.first.quantity, '2');
    });
  });

  group('quantityError', () {
    test('mayor que lo pendiente → error', () {
      final row =
          SgaReceptionBulkDistributionLogic.buildRows([_line(1)], false).first;
      row.quantity = '11';
      expect(SgaReceptionBulkDistributionLogic.quantityError(row, false),
          isNotNull);
    });

    test('decimal en traslado → error', () {
      final row =
          SgaReceptionBulkDistributionLogic.buildRows([_line(1)], true).first;
      row.quantity = '1.5';
      expect(SgaReceptionBulkDistributionLogic.quantityError(row, true),
          isNotNull);
    });

    test('válida → null', () {
      final row =
          SgaReceptionBulkDistributionLogic.buildRows([_line(1)], true).first;
      row.quantity = '3';
      expect(
          SgaReceptionBulkDistributionLogic.quantityError(row, true), isNull);
    });
  });

  group('payloads', () {
    test('bulk-distribute: una entrada por línea con su slot', () {
      final rows = SgaReceptionBulkDistributionLogic.buildRows([
        _line(1, preferred: [
          {'id': 50, 'code': 'A-01'}
        ]),
      ], false);
      rows.first.quantity = '4';
      final p = SgaReceptionBulkDistributionLogic.buildDistributePayload(
          rows, ' nota ');
      expect(p['lines'], [
        {'line_id': 1, 'to_slot_id': 50, 'quantity': 4, 'observations': 'nota'}
      ]);
    });

    test('bulk-crossdock: cabecera común y cantidades por línea', () {
      final rows = SgaReceptionBulkDistributionLogic.buildRows(
          [_line(1), _line(2)], true);
      final fields = SgaReceptionBulkDistributionLogic.crossdockFields(
        warehouseToId: '7',
        datetime: '2026-11-11 10:00',
        confirmDays: 3,
        vehiclePlate: '  ',
      );
      final p = SgaReceptionBulkDistributionLogic.buildCrossdockPayload(
        fields: fields,
        rows: rows,
        stagingSlotId: 9,
        groupUuid: 'uuid-1',
        printCopies: 2,
      );
      expect(p['id_warehouse_to'], '7');
      expect(p.containsKey('vehicle_plate'), isFalse);
      expect(p['staging_slot_id'], 9);
      expect(p['group_uuid'], 'uuid-1');
      expect(p['qr_confirmed'], 1);
      expect(p['print_copies'], 2);
      expect(p['lines'], [
        {'line_id': 1, 'quantity': 10},
        {'line_id': 2, 'quantity': 10},
      ]);
    });

    test('albarán: articles con todas las líneas y reutiliza el uuid', () {
      final rows =
          SgaReceptionBulkDistributionLogic.buildRows([_line(1)], true);
      final p = SgaReceptionBulkDistributionLogic.buildRenderPayload(
        fields: {'id_warehouse_to': '7'},
        rows: rows,
        groupUuid: 'uuid-1',
      );
      expect(p['articles'], [
        {'reception_line_id': 1, 'quantity': 10}
      ]);
      expect(p['group_uuid'], 'uuid-1');
    });
  });

  group('printSnapshot', () {
    test('cambia si cambia una cantidad', () {
      final rows =
          SgaReceptionBulkDistributionLogic.buildRows([_line(1)], true);
      String snap() => SgaReceptionBulkDistributionLogic.printSnapshot(
            warehouseToId: '7',
            stagingSlotId: 9,
            datetime: 'x',
            confirmDays: '3',
            vehiclePlate: '',
            observations: '',
            rows: rows,
          );
      final before = snap();
      rows.first.quantity = '5';
      expect(snap(), isNot(before));
    });
  });

  group('errorLineId', () {
    test('lee line_id del 422', () {
      expect(
          SgaReceptionBulkDistributionLogic.errorLineId(
              {'line_id': 12, 'errors': 'x'}),
          '12');
    });

    test('sin line_id → null', () {
      expect(SgaReceptionBulkDistributionLogic.errorLineId({'errors': 'x'}),
          isNull);
      expect(SgaReceptionBulkDistributionLogic.errorLineId('x'), isNull);
    });
  });
}
