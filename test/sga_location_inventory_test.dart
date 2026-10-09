import 'package:flutter_application_1/services/sga_location_inventory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('slotIdsFromFailedLines / canOffer', () {
    test('huecos sin repetir y en orden; ignora líneas sin slot', () {
      final failed = [
        {'line_id': 1, 'slot_id': 10, 'article_id': 5},
        {'line_id': 2, 'slot_id': '10', 'article_id': 6},
        {'line_id': 3, 'kit_id': 9}, // sin slot_id
        {'line_id': 4, 'slot_id': 11},
      ];
      expect(SgaLocationInventory.slotIdsFromFailedLines(failed), [10, 11]);
    });

    test('sin almacén o sin huecos no se ofrece', () {
      expect(
          SgaLocationInventory.canOffer(null, [
            {'slot_id': 1}
          ]),
          isFalse);
      expect(
          SgaLocationInventory.canOffer(3, [
            {'line_id': 1}
          ]),
          isFalse);
      expect(
          SgaLocationInventory.canOffer(3, [
            {'slot_id': 1}
          ]),
          isTrue);
    });
  });

  group('buildItems', () {
    final rows = [
      {
        'article_id': 7,
        'slot_id': 10,
        'quantity': 4,
        'article': {'short_desc': 'Zeta', 'sku_code': '000000000001201187'},
        'slot': {'code': 'A-01'},
      },
      {
        'article_id': 5,
        'slot_id': 10,
        'quantity': '2.5',
        'article': {'short_desc': 'Alfa', 'sku_code': '123'},
        'slot': {'code': 'A-01'},
      },
      {
        'article_id': 7,
        'slot_id': 11,
        'quantity': 1,
        'article': {'short_desc': 'Zeta', 'sku_code': '000000000001201187'},
        'slot': {'code': 'A-02'},
      },
    ];

    test('agrupa por artículo, suma el stock y quita los ceros del SKU', () {
      final items = SgaLocationInventory.buildItems(rows, warehouseId: 1);
      expect(items.length, 2);
      final zeta = items.firstWhere((i) => i['articleId'] == 7);
      expect(zeta['code'], '1201187');
      expect(zeta['systemQty'], 5.0);
      expect(
          (zeta['slots'] as List).map((s) => s['slotCode']), ['A-01', 'A-02']);
      expect(zeta['warehouseId'], 1);
      final alfa = items.firstWhere((i) => i['articleId'] == 5);
      expect(alfa['systemQty'], 2.5);
    });

    test('los artículos rechazados por SAP van primero', () {
      final normal = SgaLocationInventory.buildItems(rows, warehouseId: 1);
      expect(normal.first['name'], 'Alfa'); // orden alfabético
      final rejected = SgaLocationInventory.buildItems(rows,
          warehouseId: 1, rejectedArticleIds: {7});
      expect(rejected.first['name'], 'Zeta');
    });

    test('con onlyPairs solo entran los artículos con incidencia en su hueco',
        () {
      final items = SgaLocationInventory.buildItems(rows,
          warehouseId: 1, onlyPairs: {'7|10'});
      expect(items.length, 1);
      expect(items.first['articleId'], 7);
      expect((items.first['slots'] as List).map((s) => s['slotId']), [10]);
    });

    test('rejectedPairs: parejas articulo|hueco de las líneas', () {
      expect(
          SgaLocationInventory.rejectedPairs([
            {'article_id': 7, 'slot_id': 10},
            {'article_id': '5', 'slot_id': '11'},
            {'kit_id': 3, 'slot_id': 12},
          ]),
          {'7|10', '5|11'});
    });

    test('ignora filas sin artículo o sin hueco', () {
      final items = SgaLocationInventory.buildItems([
        {'slot_id': 1, 'quantity': 3},
        {'article_id': 2, 'quantity': 3},
      ], warehouseId: 1);
      expect(items, isEmpty);
    });
  });
}
