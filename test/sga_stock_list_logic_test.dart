/// Tests unitarios para [SgaStockListLogic].
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_stock_list_logic.dart';

void main() {
  group('SgaStockListLogic.formatElement', () {
    test('mapea todos los campos correctamente', () {
      final element = {
        'id': 3,
        'quantity': 50,
        'article': {'sku_code': 'SKU-001', 'short_desc': 'Tornillo M8'},
        'slot': {
          'code': 'A-01',
          'denominacion': 'Estantería A',
          'warehouse': {'name': 'Almacén Central'},
          'dependency': {'name': 'Recepción'},
        },
      };
      final result = SgaStockListLogic.formatElement(element);

      expect(result['gp_id'], 3);
      expect(result['Almacén'], 'Almacén Central');
      expect(result['SKU'], 'SKU-001');
      expect(result['Artículo'], 'Tornillo M8');
      expect(result['Cantidad'], 50);
      expect(result['Slot'], 'A-01');
      expect(result['Denominación'], 'Estantería A');
      expect(result['Dependencia'], 'Recepción');
    });

    test('element null → campos con guión o vacío por defecto', () {
      final result = SgaStockListLogic.formatElement(null);

      expect(result['gp_id'], '');
      expect(result['Almacén'], '—');
      expect(result['SKU'], '—');
      expect(result['Artículo'], '—');
      expect(result['Cantidad'], '');
      expect(result['Slot'], '—');
      expect(result['Denominación'], '—');
      expect(result['Dependencia'], '—');
    });

    test('slot null → Almacén, Slot, Denominación y Dependencia con guión', () {
      final element = {'id': 1, 'slot': null, 'article': null};
      final result = SgaStockListLogic.formatElement(element);

      expect(result['Almacén'], '—');
      expect(result['Slot'], '—');
      expect(result['Denominación'], '—');
      expect(result['Dependencia'], '—');
    });

    test('article null → SKU y Artículo con guión', () {
      final element = {'id': 1, 'article': null};
      final result = SgaStockListLogic.formatElement(element);

      expect(result['SKU'], '—');
      expect(result['Artículo'], '—');
    });

    test('slot sin warehouse → Almacén con guión', () {
      final element = {
        'slot': {'code': 'B-02', 'denominacion': 'Zona B'},
      };
      final result = SgaStockListLogic.formatElement(element);
      expect(result['Almacén'], '—');
    });

    test('slot sin dependency → Dependencia con guión', () {
      final element = {
        'slot': {'code': 'C-01', 'dependency': null},
      };
      final result = SgaStockListLogic.formatElement(element);
      expect(result['Dependencia'], '—');
    });

    test('id ausente → gp_id es cadena vacía', () {
      final result = SgaStockListLogic.formatElement({});
      expect(result['gp_id'], '');
    });

    test('quantity ausente → Cantidad es cadena vacía', () {
      final result = SgaStockListLogic.formatElement({});
      expect(result['Cantidad'], '');
    });
  });
}
