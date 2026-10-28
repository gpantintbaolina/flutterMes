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
      final element = {
        'warehouse': {'code': 'W1'}
      };
      final result = SgaEntryOutListLogic.formatElement(element);
      expect(result['Almacén'], '');
    });

    test('movement_type sin description → Tipo de Movimiento vacío', () {
      final element = {
        'movement_type': {'id': 3}
      };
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

  group('SgaEntryOutListLogic.formatElement — imputación de la salida', () {
    test('salida con orden de trabajo SAP: orden, equipo y sin centro de coste',
        () {
      final result = SgaEntryOutListLogic.formatElement({
        'internal_order': {
          'sap_orden_aufnr': '000501212141',
          'cost_center': null,
          'sap_orden': {
            'ktext': 'Reparación barredora',
            'equnr': '000000000010001234',
            'eqktx': 'Barredora 12',
          },
        },
      });

      expect(
          result['Orden de trabajo SAP'], '501212141 · Reparación barredora');
      expect(result['Equipo'], '10001234 · Barredora 12');
      expect(result['Centro de coste'], '');
    });

    test('salida imputada a centro de coste: sin orden ni equipo', () {
      final result = SgaEntryOutListLogic.formatElement({
        'internal_order': {
          'sap_orden_aufnr': null,
          'cost_center': 'L228C01',
          'sap_orden': null
        },
      });

      expect(result['Orden de trabajo SAP'], '');
      expect(result['Equipo'], '');
      expect(result['Centro de coste'], 'L228C01');
    });

    test('orden SAP sin descripción ni equipo sincronizados: solo el número',
        () {
      final result = SgaEntryOutListLogic.formatElement({
        'internal_order': {
          'sap_orden_aufnr': '000501212141',
          'sap_orden': null
        },
      });

      expect(result['Orden de trabajo SAP'], '501212141');
      expect(result['Equipo'], '');
    });

    test('movimiento sin orden (ajuste, traslado, entrada): columnas vacías',
        () {
      final result =
          SgaEntryOutListLogic.formatElement({'id': 5, 'internal_order': null});

      expect(result['Orden de trabajo SAP'], '');
      expect(result['Equipo'], '');
      expect(result['Centro de coste'], '');
    });
  });
}
