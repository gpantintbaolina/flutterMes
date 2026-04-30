/// Tests unitarios para [SgaEntryOutListLogic].
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_entry_out_list_logic.dart';

void main() {
  group('SgaEntryOutListLogic.formatElement', () {
    test('mapea todos los campos correctamente', () {
      final element = {
        'id': 12,
        'amount': 100,
        'warehouse': {'name': 'Depósito Norte'},
        'article': {'short_desc': 'Palé de madera'},
        'movement_type': {'description': 'Entrada por compra'},
      };
      final result = SgaEntryOutListLogic.formatElement(element);

      expect(result['gp_id'], 12);
      expect(result['Almacén'], 'Depósito Norte');
      expect(result['Artículo'], 'Palé de madera');
      expect(result['Cantidad stock del artículo'], 100);
      expect(result['Tipo de Movimiento'], 'Entrada por compra');
    });

    test('element null → todos los campos vacíos', () {
      final result = SgaEntryOutListLogic.formatElement(null);

      expect(result['gp_id'], '');
      expect(result['Almacén'], '');
      expect(result['Artículo'], '');
      expect(result['Cantidad stock del artículo'], '');
      expect(result['Tipo de Movimiento'], '');
    });

    test('warehouse null → Almacén vacío', () {
      final element = {'id': 1, 'warehouse': null};
      final result = SgaEntryOutListLogic.formatElement(element);
      expect(result['Almacén'], '');
    });

    test('article null → Artículo vacío', () {
      final element = {'id': 1, 'article': null};
      final result = SgaEntryOutListLogic.formatElement(element);
      expect(result['Artículo'], '');
    });

    test('movement_type null → Tipo de Movimiento vacío', () {
      final element = {'id': 1, 'movement_type': null};
      final result = SgaEntryOutListLogic.formatElement(element);
      expect(result['Tipo de Movimiento'], '');
    });

    test('warehouse sin name → Almacén vacío', () {
      final element = {'warehouse': {'code': 'W1'}};
      final result = SgaEntryOutListLogic.formatElement(element);
      expect(result['Almacén'], '');
    });

    test('movement_type sin description → Tipo de Movimiento vacío', () {
      final element = {'movement_type': {'id': 3}};
      final result = SgaEntryOutListLogic.formatElement(element);
      expect(result['Tipo de Movimiento'], '');
    });

    test('id ausente → gp_id es cadena vacía', () {
      final result = SgaEntryOutListLogic.formatElement({});
      expect(result['gp_id'], '');
    });

    test('amount ausente → Cantidad stock del artículo es cadena vacía', () {
      final result = SgaEntryOutListLogic.formatElement({});
      expect(result['Cantidad stock del artículo'], '');
    });
  });
}
