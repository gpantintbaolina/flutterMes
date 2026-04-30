/// Tests unitarios para [SgaLocationUnifiedLogic].
///
/// Cubre: condición de envío cross docking, avance de pasos (interno y cross),
/// formateo de fecha/hora, clamp de cantidad, detección de exceso de stock,
/// filtrado de slots, parsing de almacenes y construcción del payload de
/// artículos para impresión de QR.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_location_unified_logic.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // canSubmitCross
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.canSubmitCross', () {
    Map<int, int> oneArticle() => {1: 3};

    test('todos los requisitos cumplidos → true', () {
      expect(
        SgaLocationUnifiedLogic.canSubmitCross(
          selectedWarehouse: 1,
          selectedDestWarehouse: 2,
          selectedQuantities: oneArticle(),
          qrConfirmed: true,
        ),
        isTrue,
      );
    });

    test('sin almacén origen → false', () {
      expect(
        SgaLocationUnifiedLogic.canSubmitCross(
          selectedWarehouse: null,
          selectedDestWarehouse: 2,
          selectedQuantities: oneArticle(),
          qrConfirmed: true,
        ),
        isFalse,
      );
    });

    test('sin almacén destino → false', () {
      expect(
        SgaLocationUnifiedLogic.canSubmitCross(
          selectedWarehouse: 1,
          selectedDestWarehouse: null,
          selectedQuantities: oneArticle(),
          qrConfirmed: true,
        ),
        isFalse,
      );
    });

    test('sin artículos seleccionados → false', () {
      expect(
        SgaLocationUnifiedLogic.canSubmitCross(
          selectedWarehouse: 1,
          selectedDestWarehouse: 2,
          selectedQuantities: {},
          qrConfirmed: true,
        ),
        isFalse,
      );
    });

    test('origen == destino → false', () {
      expect(
        SgaLocationUnifiedLogic.canSubmitCross(
          selectedWarehouse: 1,
          selectedDestWarehouse: 1,
          selectedQuantities: oneArticle(),
          qrConfirmed: true,
        ),
        isFalse,
      );
    });

    test('QR no confirmado → false', () {
      expect(
        SgaLocationUnifiedLogic.canSubmitCross(
          selectedWarehouse: 1,
          selectedDestWarehouse: 2,
          selectedQuantities: oneArticle(),
          qrConfirmed: false,
        ),
        isFalse,
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // canStepContinue
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.canStepContinue', () {
    test('paso 0 sin almacén → false', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 0,
          selectedWarehouse: null,
          selectedQuantities: {},
          tipo: 'interno',
          canSubmitCrossValue: false,
        ),
        isFalse,
      );
    });

    test('paso 0 con almacén → true', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 0,
          selectedWarehouse: 5,
          selectedQuantities: {},
          tipo: 'interno',
          canSubmitCrossValue: false,
        ),
        isTrue,
      );
    });

    test('paso 1 sin artículos → false', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 1,
          selectedWarehouse: 5,
          selectedQuantities: {},
          tipo: 'interno',
          canSubmitCrossValue: false,
        ),
        isFalse,
      );
    });

    test('paso 1 con artículos → true', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 1,
          selectedWarehouse: 5,
          selectedQuantities: {10: 2},
          tipo: 'interno',
          canSubmitCrossValue: false,
        ),
        isTrue,
      );
    });

    test('paso 2 interno → siempre false', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 2,
          selectedWarehouse: 5,
          selectedQuantities: {10: 2},
          tipo: 'interno',
          canSubmitCrossValue: true,
        ),
        isFalse,
      );
    });

    test('paso 2 cross con canSubmitCross true → true', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 2,
          selectedWarehouse: 1,
          selectedQuantities: {10: 2},
          tipo: 'cross',
          canSubmitCrossValue: true,
        ),
        isTrue,
      );
    });

    test('paso 2 cross con canSubmitCross false → false', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 2,
          selectedWarehouse: 1,
          selectedQuantities: {10: 2},
          tipo: 'cross',
          canSubmitCrossValue: false,
        ),
        isFalse,
      );
    });

    test('paso fuera de rango → false', () {
      expect(
        SgaLocationUnifiedLogic.canStepContinue(
          currentStep: 99,
          selectedWarehouse: 1,
          selectedQuantities: {10: 2},
          tipo: 'interno',
          canSubmitCrossValue: false,
        ),
        isFalse,
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // formatDateTime
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.formatDateTime', () {
    test('formatea fecha y hora con cero-relleno', () {
      final dt = DateTime(2024, 3, 5, 9, 7);
      expect(SgaLocationUnifiedLogic.formatDateTime(dt), '2024-03-05 09:07');
    });

    test('medianoche se formatea correctamente', () {
      final dt = DateTime(2025, 12, 31, 0, 0);
      expect(SgaLocationUnifiedLogic.formatDateTime(dt), '2025-12-31 00:00');
    });

    test('hora y minuto de dos dígitos no añade cero extra', () {
      final dt = DateTime(2023, 11, 20, 14, 35);
      expect(SgaLocationUnifiedLogic.formatDateTime(dt), '2023-11-20 14:35');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // clampQuantity
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.clampQuantity', () {
    test('input == stockQty → devuelve input sin cambios', () {
      expect(SgaLocationUnifiedLogic.clampQuantity(5, 5), 5);
    });

    test('input < stockQty → devuelve input sin cambios', () {
      expect(SgaLocationUnifiedLogic.clampQuantity(3, 10), 3);
    });

    test('input > stockQty → devuelve stockQty', () {
      expect(SgaLocationUnifiedLogic.clampQuantity(15, 10), 10);
    });

    test('input 0 → 0', () {
      expect(SgaLocationUnifiedLogic.clampQuantity(0, 5), 0);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // exceedsStock
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.exceedsStock', () {
    test('qty < stockQty → false', () {
      expect(SgaLocationUnifiedLogic.exceedsStock(3, 10), isFalse);
    });

    test('qty == stockQty → false', () {
      expect(SgaLocationUnifiedLogic.exceedsStock(10, 10), isFalse);
    });

    test('qty > stockQty → true', () {
      expect(SgaLocationUnifiedLogic.exceedsStock(11, 10), isTrue);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // filterSlots
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.filterSlots', () {
    final slots = [
      {'code': 'A-01', 'denominacion': 'Zona Entrada'},
      {'code': 'B-02', 'denominacion': 'Cuarentena Norte'},
      {'code': 'C-03', 'denominacion': 'Almacenamiento'},
    ];

    test('query vacío → devuelve todos', () {
      expect(SgaLocationUnifiedLogic.filterSlots(slots, ''), slots);
    });

    test('coincide con código exacto (case-insensitive)', () {
      final result = SgaLocationUnifiedLogic.filterSlots(slots, 'a-01');
      expect(result.length, 1);
      expect((result[0] as Map)['code'], 'A-01');
    });

    test('coincide con denominacion parcial', () {
      final result = SgaLocationUnifiedLogic.filterSlots(slots, 'norte');
      expect(result.length, 1);
      expect((result[0] as Map)['denominacion'], 'Cuarentena Norte');
    });

    test('sin coincidencias → lista vacía', () {
      expect(SgaLocationUnifiedLogic.filterSlots(slots, 'xyz'), isEmpty);
    });

    test('query vacío con lista vacía → lista vacía', () {
      expect(SgaLocationUnifiedLogic.filterSlots([], ''), isEmpty);
    });

    test('múltiples resultados cuando ambos campos coinciden', () {
      final result = SgaLocationUnifiedLogic.filterSlots(slots, 'a');
      expect(result.length, greaterThanOrEqualTo(2));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // parseWarehouseOptions
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.parseWarehouseOptions', () {
    final warehouses = [
      {'id': 1, 'name': 'Almacén Central'},
      {'id': 2, 'name': 'Depósito Norte'},
      {'id': 3, 'name': 'Zona Sur'},
    ];

    test('sin exclusiones devuelve todos', () {
      final result = SgaLocationUnifiedLogic.parseWarehouseOptions(warehouses);
      expect(result.length, 3);
    });

    test('excluye el id indicado', () {
      final result = SgaLocationUnifiedLogic.parseWarehouseOptions(warehouses,
          excluded: {2});
      expect(result.length, 2);
      expect(result.any((r) => r['value'] == 2), isFalse);
    });

    test('deduplica entradas con el mismo id', () {
      final dups = [
        {'id': 1, 'name': 'A'},
        {'id': 1, 'name': 'A bis'},
      ];
      expect(SgaLocationUnifiedLogic.parseWarehouseOptions(dups).length, 1);
    });

    test('usa campo label cuando no hay name', () {
      final opts = [
        {'id': 5, 'label': 'Via etiqueta'},
      ];
      final result = SgaLocationUnifiedLogic.parseWarehouseOptions(opts);
      expect(result[0]['label'], 'Via etiqueta');
    });

    test('lista vacía → vacía', () {
      expect(SgaLocationUnifiedLogic.parseWarehouseOptions([]), isEmpty);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // getSelectedStocks
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.getSelectedStocks', () {
    final stocks = [
      {'id': 10, 'article': null},
      {'id': 20, 'article': null},
      {'id': 30, 'article': null},
    ];

    test('devuelve solo los stocks con id en selectedQuantities', () {
      final result =
          SgaLocationUnifiedLogic.getSelectedStocks(stocks, {10: 2, 30: 5});
      expect(result.length, 2);
      expect((result[0] as Map)['id'], 10);
      expect((result[1] as Map)['id'], 30);
    });

    test('selectedQuantities vacío → lista vacía', () {
      expect(SgaLocationUnifiedLogic.getSelectedStocks(stocks, {}), isEmpty);
    });

    test('stocks vacíos → lista vacía', () {
      expect(SgaLocationUnifiedLogic.getSelectedStocks([], {10: 1}), isEmpty);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // buildPrintArticles
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaLocationUnifiedLogic.buildPrintArticles', () {
    test('construye payload correcto para impresión', () {
      final stocks = [
        {
          'id': 1,
          'article': {'sku_code': 'SKU-01', 'short_desc': 'Cable eléctrico'},
        },
        {
          'id': 2,
          'article': {'sku_code': 'SKU-02', 'short_desc': 'Tubo PVC'},
        },
      ];
      final selected = {1: 4, 2: 10};
      final result =
          SgaLocationUnifiedLogic.buildPrintArticles(stocks, selected);

      expect(result.length, 2);
      expect(result[0]['code'], 'SKU-01');
      expect(result[0]['desc'], 'Cable eléctrico');
      expect(result[0]['qty'], 4);
      expect(result[1]['qty'], 10);
    });

    test('ignora stocks no seleccionados', () {
      final stocks = [
        {
          'id': 1,
          'article': {'sku_code': 'A', 'short_desc': 'Artículo A'}
        },
        {
          'id': 2,
          'article': {'sku_code': 'B', 'short_desc': 'Artículo B'}
        },
      ];
      final result = SgaLocationUnifiedLogic.buildPrintArticles(stocks, {1: 3});
      expect(result.length, 1);
      expect(result[0]['code'], 'A');
    });

    test('article null → code y desc vacíos', () {
      final stocks = [
        {'id': 5, 'article': null},
      ];
      final result = SgaLocationUnifiedLogic.buildPrintArticles(stocks, {5: 2});
      expect(result[0]['code'], '');
      expect(result[0]['desc'], '');
      expect(result[0]['qty'], 2);
    });

    test('selectedQuantities vacío → lista vacía', () {
      final stocks = [
        {
          'id': 1,
          'article': {'sku_code': 'X', 'short_desc': 'Y'}
        },
      ];
      expect(SgaLocationUnifiedLogic.buildPrintArticles(stocks, {}), isEmpty);
    });
  });
}
