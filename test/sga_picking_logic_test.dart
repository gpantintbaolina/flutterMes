/// Tests unitarios para [SgaPickingLogic].
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_picking_logic.dart';

void main() {
  group('workOrderRows', () {
    test('lista todos los datos de la orden de trabajo y el centro de coste',
        () {
      final rows = SgaPickingLogic.workOrderRows({
        'sap_orden_aufnr': '000501210309',
        'cost_center': 'L0901',
        'sap_orden': {
          'aufnr': '000501210309',
          'auart': 'ZM01',
          'ilart': 'COR',
          'ilatx': 'Correctivo',
          'ktext': '1105 TESTIGO ENCENDIDO FALTA POTENCIA',
          'equnr': 'L0110110500',
          'eqktx': 'Comp. c/lateral  1105',
          'gstrp': '2026-10-28T00:00:00.000000Z',
        },
      });
      expect(rows, [
        ('Orden de trabajo (AUFNR)', '501210309'),
        ('Descripción tarea (KTEXT)', '1105 TESTIGO ENCENDIDO FALTA POTENCIA'),
        ('Tipo de orden (AUART)', 'ZM01'),
        ('Tipo de actividad (ILART)', 'COR · Correctivo'),
        ('Equipo (EQUNR)', 'L0110110500'),
        ('Descripción equipo (EQKTX)', 'Comp. c/lateral 1105'),
        ('Fecha inicio (GSTRP)', '28/10/2026'),
        ('Centro de coste', 'L0901'),
      ]);
    });

    test('solo centro de coste, sin orden de trabajo', () {
      expect(SgaPickingLogic.workOrderRows({'cost_center': 'L0901'}),
          [('Centro de coste', 'L0901')]);
    });

    test('orden sin datos: lista vacía', () {
      expect(SgaPickingLogic.workOrderRows({'code': 'INT-1'}), isEmpty);
    });

    test('AUFNR sin fila de SAP sincronizada', () {
      expect(SgaPickingLogic.workOrderRows({'sap_orden_aufnr': '000501222940'}),
          [('Orden de trabajo (AUFNR)', '501222940')]);
    });
  });
}
