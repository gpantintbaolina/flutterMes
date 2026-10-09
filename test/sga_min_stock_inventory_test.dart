import 'package:flutter_application_1/services/sga_min_stock_inventory.dart';
import 'package:flutter_test/flutter_test.dart';

SgaMinStockEntry _entry({
  dynamic articleId = 2217,
  num? minStock = 21,
  dynamic slotId = 10,
  double stockQty = 30,
  double selectedQty = 0,
}) =>
    SgaMinStockEntry(
      articleId: articleId,
      name: 'ROTULA',
      code: '000000000001207221',
      minStock: minStock,
      slotId: slotId,
      slotCode: 'A-$slotId',
      stockQty: stockQty,
      selectedQty: selectedQty,
    );

void main() {
  group('parseDueArticleIds', () {
    test('usa article_id y no el id de la fila de inventario', () {
      final res = {
        'success': true,
        'data': [
          {'id': 1, 'article_id': 2217, 'warehouse_id': 1},
        ],
      };
      expect(SgaMinStockInventory.parseDueArticleIds(res), {2217});
    });

    test('respuesta inesperada -> vacío', () {
      expect(SgaMinStockInventory.parseDueArticleIds(null), isEmpty);
      expect(SgaMinStockInventory.parseDueArticleIds({'data': 'x'}), isEmpty);
    });
  });

  group('belowMinItems', () {
    List<Map<String, dynamic>> run(List<SgaMinStockEntry> entries,
            {Set<dynamic> due = const {2217}}) =>
        SgaMinStockInventory.belowMinItems(
            entries: entries, dueArticleIds: due, warehouseId: 1);

    test('restante <= mínimo y pendiente -> se pide inventario', () {
      final items = run([_entry(stockQty: 30, selectedQty: 9)]);
      expect(items, hasLength(1));
      expect(items.first['articleId'], 2217);
      expect(items.first['remainingQty'], 21.0);
      expect(items.first['warehouseId'], 1);
    });

    test('restante por encima del mínimo -> nada', () {
      expect(run([_entry(stockQty: 30, selectedQty: 8)]), isEmpty);
    });

    test('artículo no pendiente -> nada', () {
      expect(run([_entry(selectedQty: 30)], due: {999}), isEmpty);
    });

    test('sin min_stock -> nada', () {
      expect(run([_entry(minStock: null, selectedQty: 30)]), isEmpty);
    });

    test('SPEC-076: usa el mínimo del almacén enviado por inventory/due', () {
      SgaMinStockInventory.clearWarehouseMinStock();
      SgaMinStockInventory.parseDueArticleIds({
        'data': [
          {'id': 1, 'article_id': 2217, 'warehouse_id': 1, 'min_stock': 5},
        ],
      });
      // General 21: con 21 restantes saltaría; con el del almacén (5) no.
      expect(run([_entry(stockQty: 30, selectedQty: 9)]), isEmpty);
      final items = run([_entry(stockQty: 30, selectedQty: 25)]);
      expect(items, hasLength(1));
      expect(items.first['minStock'], 5);
      SgaMinStockInventory.clearWarehouseMinStock();
    });

    test('SPEC-076: min_stock null en el almacén -> sin recuento', () {
      SgaMinStockInventory.clearWarehouseMinStock();
      SgaMinStockInventory.parseDueArticleIds({
        'data': [
          {'id': 1, 'article_id': 2217, 'warehouse_id': 1, 'min_stock': null},
        ],
      });
      expect(run([_entry(selectedQty: 30)]), isEmpty);
      SgaMinStockInventory.clearWarehouseMinStock();
    });

    test('SPEC-076: backend sin min_stock -> usa el general', () {
      SgaMinStockInventory.clearWarehouseMinStock();
      SgaMinStockInventory.parseDueArticleIds({
        'data': [
          {'id': 1, 'article_id': 2217, 'warehouse_id': 1},
        ],
      });
      expect(run([_entry(stockQty: 30, selectedQty: 9)]), hasLength(1));
      SgaMinStockInventory.clearWarehouseMinStock();
    });

    test('agrupa varios slots del mismo artículo', () {
      final items = run([
        _entry(slotId: 1, stockQty: 15, selectedQty: 5),
        _entry(slotId: 2, stockQty: 15, selectedQty: 4),
      ]);
      expect(items, hasLength(1));
      expect(items.first['systemQty'], 30.0);
      expect(items.first['remainingQty'], 21.0);
      expect(items.first['slots'], hasLength(2));
    });
  });
}
