/// Tests unitarios para [SgaAlbaranFormLogic].
///
/// Cubre: checks de albarán/precio, formato de precio, total de línea,
/// condición de paso 0, etiquetas de slots y mapeo de producto crudo.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_albaran_form_logic.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // allAlbaranChecked
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.allAlbaranChecked', () {
    test('lista vacía → false', () {
      expect(SgaAlbaranFormLogic.allAlbaranChecked([]), isFalse);
    });

    test('todos checked → true', () {
      final products = [
        {'albaranCheck': true},
        {'albaranCheck': true},
      ];
      expect(SgaAlbaranFormLogic.allAlbaranChecked(products), isTrue);
    });

    test('alguno sin check → false', () {
      final products = [
        {'albaranCheck': true},
        {'albaranCheck': false},
      ];
      expect(SgaAlbaranFormLogic.allAlbaranChecked(products), isFalse);
    });

    test('albaranCheck ausente (null) → false', () {
      final products = [
        {'albaranCheck': null},
      ];
      expect(SgaAlbaranFormLogic.allAlbaranChecked(products), isFalse);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // allPriceChecked
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.allPriceChecked', () {
    test('lista vacía → false', () {
      expect(SgaAlbaranFormLogic.allPriceChecked([]), isFalse);
    });

    test('todos checked → true', () {
      final products = [
        {'priceCheck': true},
        {'priceCheck': true},
      ];
      expect(SgaAlbaranFormLogic.allPriceChecked(products), isTrue);
    });

    test('alguno sin check → false', () {
      final products = [
        {'priceCheck': true},
        {'priceCheck': false},
      ];
      expect(SgaAlbaranFormLogic.allPriceChecked(products), isFalse);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // formatPrice
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.formatPrice', () {
    test('8.5 → "8,50 €"', () {
      expect(SgaAlbaranFormLogic.formatPrice(8.5), '8,50 €');
    });

    test('0.0 → "0,00 €"', () {
      expect(SgaAlbaranFormLogic.formatPrice(0.0), '0,00 €');
    });

    test('1234.567 → "1234,57 €" (redondeo estándar)', () {
      expect(SgaAlbaranFormLogic.formatPrice(1234.567), '1234,57 €');
    });

    test('precio exacto entero → dos decimales', () {
      expect(SgaAlbaranFormLogic.formatPrice(100.0), '100,00 €');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // lineTotal
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.lineTotal', () {
    test('5 uds × 10,00 € = 50,00 €', () {
      expect(SgaAlbaranFormLogic.lineTotal(10.0, 5), 50.0);
    });

    test('precio cero → total cero', () {
      expect(SgaAlbaranFormLogic.lineTotal(0.0, 3), 0.0);
    });

    test('cantidad cero → total cero', () {
      expect(SgaAlbaranFormLogic.lineTotal(9.99, 0), 0.0);
    });

    test('precio decimal × cantidad entera', () {
      expect(SgaAlbaranFormLogic.lineTotal(1.5, 4), closeTo(6.0, 0.001));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // canContinueStep0
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.canContinueStep0', () {
    test('null → no se puede continuar', () {
      expect(SgaAlbaranFormLogic.canContinueStep0(null), isFalse);
    });

    test('true (hay daños) → se puede continuar', () {
      expect(SgaAlbaranFormLogic.canContinueStep0(true), isTrue);
    });

    test('false (sin daños) → se puede continuar', () {
      expect(SgaAlbaranFormLogic.canContinueStep0(false), isTrue);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // slotLabel
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.slotLabel', () {
    test('code y denominacion → combinados con " - "', () {
      final slot = {'code': 'A1', 'denominacion': 'Estantería principal'};
      expect(SgaAlbaranFormLogic.slotLabel(slot), 'A1 - Estantería principal');
    });

    test('solo code → sin separador', () {
      final slot = {'code': 'B2'};
      expect(SgaAlbaranFormLogic.slotLabel(slot), 'B2');
    });

    test('solo denominacion → sin separador', () {
      final slot = {'denominacion': 'Cuarentena'};
      expect(SgaAlbaranFormLogic.slotLabel(slot), 'Cuarentena');
    });

    test('ambos vacíos → cadena vacía', () {
      final slot = {'code': '', 'denominacion': ''};
      expect(SgaAlbaranFormLogic.slotLabel(slot), '');
    });

    test('campos ausentes → cadena vacía', () {
      expect(SgaAlbaranFormLogic.slotLabel({}), '');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // mapProduct
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.mapProduct', () {
    test('mapea producto completo correctamente', () {
      final raw = {
        'id': 10,
        'short_desc': 'Cable eléctrico',
        'quantity_validated': 3,
        'unit_price': 5.25,
        'unit_measure': 'ML',
        'sku_code': 'SKU-CAB-01',
        'article_id': 99,
      };
      final result = SgaAlbaranFormLogic.mapProduct(raw);

      expect(result['productoId'], 10);
      expect(result['descripcion'], 'Cable eléctrico');
      expect(result['cantidad'], 3);
      expect(result['precioUnitario'], 5.25);
      expect(result['unidadMedida'], 'ML');
      expect(result['codigoArticulo'], 'SKU-CAB-01');
      expect(result['article_id'], 99);
      expect(result['albaranCheck'], false);
      expect(result['priceCheck'], false);
    });

    test('usa short_desc con prioridad sobre name', () {
      final raw = {
        'id': 1,
        'short_desc': 'Desde short_desc',
        'name': 'Desde name',
        'quantity_validated': 1,
      };
      expect(SgaAlbaranFormLogic.mapProduct(raw)['descripcion'],
          'Desde short_desc');
    });

    test('cae a name si short_desc está ausente', () {
      final raw = {'id': 1, 'name': 'Desde name', 'quantity': 1};
      expect(
          SgaAlbaranFormLogic.mapProduct(raw)['descripcion'], 'Desde name');
    });

    test('unit_measure ausente → "unidad"', () {
      final raw = {'id': 1, 'quantity': 2};
      expect(SgaAlbaranFormLogic.mapProduct(raw)['unidadMedida'], 'unidad');
    });

    test('price como campo alternativo', () {
      final raw = {'id': 1, 'quantity': 1, 'price': 9.99};
      expect(SgaAlbaranFormLogic.mapProduct(raw)['precioUnitario'],
          closeTo(9.99, 0.001));
    });

    test('code_sku se usa cuando no hay sku_code', () {
      final raw = {'id': 1, 'quantity': 1, 'code_sku': 'ALT-CODE'};
      expect(
          SgaAlbaranFormLogic.mapProduct(raw)['codigoArticulo'], 'ALT-CODE');
    });

    test('sin precio → precioUnitario 0.0', () {
      final raw = {'id': 1, 'quantity': 2};
      expect(SgaAlbaranFormLogic.mapProduct(raw)['precioUnitario'], 0.0);
    });

    test('quantity_validated decimal se trunca a entero', () {
      final raw = {'id': 1, 'quantity_validated': 3.9};
      expect(SgaAlbaranFormLogic.mapProduct(raw)['cantidad'], 3);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // totalImporte
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaAlbaranFormLogic.totalImporte', () {
    test('lista vacía → 0.0', () {
      expect(SgaAlbaranFormLogic.totalImporte([]), 0.0);
    });

    test('suma correctamente varios productos', () {
      final products = [
        {'unit_price': 10.0, 'quantity_validated': 2},
        {'unit_price': 5.0, 'quantity_validated': 4},
      ];
      expect(SgaAlbaranFormLogic.totalImporte(products), closeTo(40.0, 0.001));
    });

    test('precio ausente se trata como 0', () {
      final products = [
        {'quantity_validated': 5},
      ];
      expect(SgaAlbaranFormLogic.totalImporte(products), 0.0);
    });

    test('usa campo price como alternativa a unit_price', () {
      final products = [
        {'price': 3.0, 'quantity': 3},
      ];
      expect(SgaAlbaranFormLogic.totalImporte(products), closeTo(9.0, 0.001));
    });
  });
}
