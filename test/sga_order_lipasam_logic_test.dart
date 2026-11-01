/// Tests unitarios para [SgaOrderLipasamLogic].
///
/// Se prueba exclusivamente la lógica pura extraída de la página
/// `sga_order_lipasam_sap.dart`: comparaciones de cantidades, formateo de
/// fechas, parsing de respuestas SAP y construcción de payloads.
///
/// No requiere widgets, contexto ni conexión de red.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_order_lipasam_logic.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // exceedsPending
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.exceedsPending', () {
    test('devuelve false cuando cantidad == pendiente', () {
      final sel = {'quantity': '5', 'cantidad_pendiente': '5'};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isFalse);
    });

    test('devuelve false cuando cantidad < pendiente', () {
      final sel = {'quantity': '3', 'cantidad_pendiente': '10'};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isFalse);
    });

    test('devuelve true cuando cantidad > pendiente', () {
      final sel = {'quantity': '11', 'cantidad_pendiente': '10'};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isTrue);
    });

    test('maneja cantidades como int (no string)', () {
      final sel = {'quantity': 8, 'cantidad_pendiente': 5};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isTrue);
    });

    test('maneja cantidades como double', () {
      final sel = {'quantity': '2.5', 'cantidad_pendiente': '2.0'};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isTrue);
    });

    test('trata cantidad nula como 0', () {
      final sel = {'cantidad_pendiente': '5'};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isFalse);
    });

    test('trata pendiente nulo como 0 — cualquier cantidad positiva excede',
        () {
      final sel = {'quantity': '1'};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isTrue);
    });

    test('cantidad 0 no excede pendiente 0', () {
      final sel = {'quantity': '0', 'cantidad_pendiente': '0'};
      expect(SgaOrderLipasamLogic.exceedsPending(sel), isFalse);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // hasNoPending (línea en rojo cuando MENGE_PDTE <= 0)
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.hasNoPending', () {
    test('true con 0 y con decimales a cero', () {
      expect(SgaOrderLipasamLogic.hasNoPending('0'), isTrue);
      expect(SgaOrderLipasamLogic.hasNoPending('0.000'), isTrue);
      expect(SgaOrderLipasamLogic.hasNoPending('0,000'), isTrue);
      expect(SgaOrderLipasamLogic.hasNoPending(0), isTrue);
    });

    test('true con valores negativos', () {
      expect(SgaOrderLipasamLogic.hasNoPending('-2'), isTrue);
      expect(SgaOrderLipasamLogic.hasNoPending(-1.5), isTrue);
    });

    test('false con pendiente positivo', () {
      expect(SgaOrderLipasamLogic.hasNoPending('3'), isFalse);
      expect(SgaOrderLipasamLogic.hasNoPending('0,5'), isFalse);
    });

    test('false si SAP no lo informa o no es un número', () {
      expect(SgaOrderLipasamLogic.hasNoPending(null), isFalse);
      expect(SgaOrderLipasamLogic.hasNoPending(''), isFalse);
      expect(SgaOrderLipasamLogic.hasNoPending('  '), isFalse);
      expect(SgaOrderLipasamLogic.hasNoPending('abc'), isFalse);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // hasUnreportedExcesses
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.hasUnreportedExcesses', () {
    test('devuelve false con lista vacía', () {
      expect(SgaOrderLipasamLogic.hasUnreportedExcesses([]), isFalse);
    });

    test('devuelve false cuando ningún ítem excede', () {
      final items = [
        {'quantity': '3', 'cantidad_pendiente': '5'},
        {'quantity': '5', 'cantidad_pendiente': '5'},
      ];
      expect(SgaOrderLipasamLogic.hasUnreportedExcesses(items), isFalse);
    });

    test('devuelve true cuando hay exceso sin reportar', () {
      final items = [
        {'quantity': '3', 'cantidad_pendiente': '5'},
        {'quantity': '10', 'cantidad_pendiente': '5'},
      ];
      expect(SgaOrderLipasamLogic.hasUnreportedExcesses(items), isTrue);
    });

    test('devuelve false cuando el exceso ya fue reportado', () {
      final items = [
        {
          'quantity': '10',
          'cantidad_pendiente': '5',
          'reported_excess': true,
        },
      ];
      expect(SgaOrderLipasamLogic.hasUnreportedExcesses(items), isFalse);
    });

    test('devuelve true si al menos un exceso sigue sin reportar', () {
      final items = [
        {
          'quantity': '10',
          'cantidad_pendiente': '5',
          'reported_excess': true,
        },
        {
          'quantity': '20',
          'cantidad_pendiente': '5',
          // reported_excess ausente → sin reportar
        },
      ];
      expect(SgaOrderLipasamLogic.hasUnreportedExcesses(items), isTrue);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // formatDate
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.formatDate', () {
    test('formatea correctamente una fecha normal', () {
      final d = DateTime(2024, 6, 15);
      expect(SgaOrderLipasamLogic.formatDate(d), '2024-06-15');
    });

    test('rellena con ceros mes y día de un dígito', () {
      final d = DateTime(2025, 1, 5);
      expect(SgaOrderLipasamLogic.formatDate(d), '2025-01-05');
    });

    test('maneja fin de año (31 de diciembre)', () {
      final d = DateTime(2023, 12, 31);
      expect(SgaOrderLipasamLogic.formatDate(d), '2023-12-31');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // parseOptions
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.parseOptions', () {
    test('convierte lista de Maps con campo id/name', () {
      final opts = [
        {'id': 1, 'name': 'Almacén A'},
        {'id': 2, 'name': 'Almacén B'},
      ];
      final result = SgaOrderLipasamLogic.parseOptions(opts);
      expect(result.length, 2);
      expect(result[0], {'value': 1, 'label': 'Almacén A'});
      expect(result[1], {'value': 2, 'label': 'Almacén B'});
    });

    test('usa campo description cuando no hay name', () {
      final opts = [
        {'id': 3, 'description': 'Depósito C'},
      ];
      final result = SgaOrderLipasamLogic.parseOptions(opts);
      expect(result[0]['label'], 'Depósito C');
    });

    test('deduplica entradas con el mismo id', () {
      final opts = [
        {'id': 1, 'name': 'A'},
        {'id': 1, 'name': 'A duplicado'},
      ];
      final result = SgaOrderLipasamLogic.parseOptions(opts);
      expect(result.length, 1);
    });

    test('acepta lista de valores planos (strings)', () {
      final opts = ['Madrid', 'Sevilla'];
      final result = SgaOrderLipasamLogic.parseOptions(opts);
      expect(result.length, 2);
      expect(result[0], {'value': 'Madrid', 'label': 'Madrid'});
    });

    test('devuelve lista vacía con entrada vacía', () {
      expect(SgaOrderLipasamLogic.parseOptions([]), isEmpty);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // parsePedidosRaw
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.parsePedidosRaw', () {
    test('convierte List de Maps correctamente', () {
      final raw = [
        {'MATNR': 'ABC', 'MENGE': '10'},
        {'MATNR': 'DEF', 'MENGE': '5'},
      ];
      final result = SgaOrderLipasamLogic.parsePedidosRaw(raw);
      expect(result.length, 2);
      expect(result[0]['MATNR'], 'ABC');
    });

    test('envuelve un solo Map en lista', () {
      final raw = {'MATNR': 'XYZ', 'MENGE': '3'};
      final result = SgaOrderLipasamLogic.parsePedidosRaw(raw);
      expect(result.length, 1);
      expect(result[0]['MATNR'], 'XYZ');
    });

    test('devuelve lista vacía cuando raw es null', () {
      expect(SgaOrderLipasamLogic.parsePedidosRaw(null), isEmpty);
    });

    test('devuelve lista vacía cuando raw es string inesperado', () {
      expect(SgaOrderLipasamLogic.parsePedidosRaw('error'), isEmpty);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // buildSapPositions
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.buildSapPositions', () {
    test('construye payload correcto desde items seleccionados', () {
      final items = [
        {
          'quantity': '3',
          'n_position_order': '000010',
          'unit_measure': 'UN',
          'codeSku': 'MAT001',
          'short_desc': 'Artículo de prueba',
          'preis': '12.50',
        },
      ];
      final result = SgaOrderLipasamLogic.buildSapPositions(items);
      expect(result.length, 1);
      expect(result[0]['posicion'], '000010');
      expect(result[0]['cantidad'], 3);
      expect(result[0]['unidadMedida'], 'UN');
      expect(result[0]['codigoArticulo'], 'MAT001');
    });

    test('redondea cantidad decimal al entero más cercano', () {
      final items = [
        {
          'quantity': '2.7',
          'n_position_order': '000020',
          'unit_measure': 'UN',
          'codeSku': 'MAT002',
          'short_desc': 'Test',
          'preis': '5',
        },
      ];
      final result = SgaOrderLipasamLogic.buildSapPositions(items);
      expect(result[0]['cantidad'], 3);
    });

    test('cantidad no parseable resulta en 0', () {
      final items = [
        {
          'quantity': 'abc',
          'n_position_order': '000030',
          'unit_measure': 'UN',
          'codeSku': 'MAT003',
          'short_desc': 'Test',
          'preis': '0',
        },
      ];
      final result = SgaOrderLipasamLogic.buildSapPositions(items);
      expect(result[0]['cantidad'], 0);
    });

    test('devuelve lista vacía cuando no hay items', () {
      expect(SgaOrderLipasamLogic.buildSapPositions([]), isEmpty);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // buildProductsPayload
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaOrderLipasamLogic.buildProductsPayload', () {
    test('construye payload de productos correcto', () {
      final positions = [
        {
          'codigoArticulo': 'SKU-01',
          'cantidad': 5,
          'unidadMedida': 'KG',
          'short_desc': 'Cemento',
          'preis': '8.00',
          'kntp': 'CC-100',
        },
      ];
      final result =
          SgaOrderLipasamLogic.buildProductsPayload(positions, 'SLOT-1');
      expect(result.length, 1);
      expect(result[0]['code_sku'], 'SKU-01');
      expect(result[0]['quantityValidated'], 5);
      expect(result[0]['unit_measure'], 'KG');
      expect(result[0]['unit_price'], 8.0);
      expect(result[0]['cost_center'], 'CC-100');
      expect(result[0]['slot_id'], 'SLOT-1');
    });

    test('preis nulo se convierte a 0.0', () {
      final positions = [
        {
          'codigoArticulo': 'SKU-02',
          'cantidad': 1,
          'unidadMedida': 'UN',
          'short_desc': 'Sin precio',
          'preis': null,
        },
      ];
      final result = SgaOrderLipasamLogic.buildProductsPayload(positions, null);
      expect(result[0]['unit_price'], 0.0);
    });

    test('preis no numérico se convierte a 0.0', () {
      final positions = [
        {
          'codigoArticulo': 'SKU-03',
          'cantidad': 2,
          'unidadMedida': 'UN',
          'short_desc': 'Precio roto',
          'preis': 'N/A',
        },
      ];
      final result = SgaOrderLipasamLogic.buildProductsPayload(positions, null);
      expect(result[0]['unit_price'], 0.0);
    });
  });

  group('normalizeSapDate', () {
    test('acepta los tres formatos de SAP', () {
      expect(SgaOrderLipasamLogic.normalizeSapDate('2026-10-03'), '2026-10-03');
      expect(SgaOrderLipasamLogic.normalizeSapDate('2026-10-03T00:00:00'),
          '2026-10-03');
      expect(SgaOrderLipasamLogic.normalizeSapDate('20261003'), '2026-10-03');
      expect(SgaOrderLipasamLogic.normalizeSapDate('03.10.2026'), '2026-10-03');
    });

    test('vacío si no la reconoce', () {
      expect(SgaOrderLipasamLogic.normalizeSapDate(null), '');
      expect(SgaOrderLipasamLogic.normalizeSapDate('0000'), '');
      expect(SgaOrderLipasamLogic.normalizeSapDate('3/10/2026'), '');
    });
  });

  group('filterByLfdat', () {
    final posiciones = [
      {'BNFPO': '10', 'LFDAT': '2026-09-28'},
      {'BNFPO': '20', 'LFDAT': '20261001'},
      {'BNFPO': '30', 'LFDAT': '06.10.2026'},
      {'BNFPO': '40', 'LFDAT': ''},
      {'BNFPO': '50', 'lfdat': '2026-10-02'},
    ];
    List<String> keys(List<Map<String, dynamic>> l) =>
        l.map((p) => p['BNFPO'].toString()).toList();

    test('deja solo las posiciones dentro del rango (inclusivo)', () {
      final r = SgaOrderLipasamLogic.filterByLfdat(
          posiciones, '2026-09-28', '2026-10-02');
      expect(keys(r), ['10', '20', '40', '50']);
    });

    test('mantiene las posiciones sin LFDAT reconocible', () {
      final r = SgaOrderLipasamLogic.filterByLfdat(
          posiciones, '2026-10-05', '2026-10-05');
      expect(keys(r), ['40']);
    });

    test('desde/hasta vacíos no filtran', () {
      expect(SgaOrderLipasamLogic.filterByLfdat(posiciones, '', '').length, 5);
      expect(
          keys(
              SgaOrderLipasamLogic.filterByLfdat(posiciones, '2026-10-02', '')),
          ['30', '40', '50']);
    });
  });

  group('SgaOrderLipasamLogic.buildSapPositions — centro de coste', () {
    test('envía kostl (centro de coste SAP) y kntp (imputación)', () {
      final out = SgaOrderLipasamLogic.buildSapPositions([
        {
          'n_position_order': '10',
          'quantity': '2',
          'unit_measure': 'UN',
          'codeSku': '1201187',
          'short_desc': 'GOMA',
          'preis': '5',
          'kntp': 'K',
          'kostl': 'L228C01',
        }
      ]);
      expect(out.single['kostl'], 'L228C01');
      expect(out.single['kntp'], 'K');
      expect(out.single['cantidad'], 2);
    });

    test('envía equipo (EQUNR + EQKTX) y orden (AUFNR) para la etiqueta', () {
      final out = SgaOrderLipasamLogic.buildSapPositions([
        {
          'n_position_order': '10',
          'quantity': '1',
          'codeSku': '1211368',
          'preis': '5',
          'kntp': 'K',
          'kostl': 'L228L46',
          'equnr': 'L0110153300',
          'eqktx': '',
          'aufnr': '000501221676',
        }
      ]);
      expect(out.single['equnr'], 'L0110153300');
      expect(out.single['eqktx'], '');
      expect(out.single['aufnr'], '000501221676');
    });
  });

  group('visibleLines', () {
    final lines = [
      {'BNFPO': '10', 'MENGE_PDTE': '5'},
      {'BNFPO': '20', 'MENGE_PDTE': '0'},
      {'BNFPO': '30', 'MENGE_PDTE': '0,000'},
      {'BNFPO': '40', 'MENGE_PDTE': ''},
    ];

    test('con el switch activo quita las líneas con pendiente 0', () {
      final out = SgaOrderLipasamLogic.visibleLines(lines, true);
      expect(out.map((l) => l['BNFPO']), ['10', '40']);
    });

    test('con el switch apagado devuelve todas', () {
      expect(SgaOrderLipasamLogic.visibleLines(lines, false).length, 4);
    });
  });

  group('líneas de varios pedidos (búsqueda por proveedor)', () {
    test('lineKey distingue la misma posición en pedidos distintos', () {
      final a = {'EBELN': '4500306599', 'BNFPO': '00010'};
      final b = {'EBELN': '4500306584', 'BNFPO': '00010'};
      expect(SgaOrderLipasamLogic.lineKey(a),
          isNot(SgaOrderLipasamLogic.lineKey(b)));
    });

    test('albaranOrder usa el pedido de las líneas validadas', () {
      expect(
          SgaOrderLipasamLogic.albaranOrder([
            {'n_pedido': '4500306599'}
          ], ''),
          '4500306599');
      expect(SgaOrderLipasamLogic.albaranOrder([], '4500000001'), '4500000001');
    });

    test('otherSelectedOrder detecta mezcla de pedidos', () {
      final sel = [
        {'n_pedido': '4500306599'}
      ];
      expect(
          SgaOrderLipasamLogic.otherSelectedOrder(sel, {'EBELN': '4500306584'}),
          '4500306599');
      expect(
          SgaOrderLipasamLogic.otherSelectedOrder(sel, {'EBELN': '4500306599'}),
          isNull);
    });
  });

  group('searchLines', () {
    final lines = [
      {'MATNR': '000000000001211368', 'TXZ01': 'FILTRO ACEITE'},
      {'MATNR': '000000000001300001', 'TXZ01': 'Pastilla freno'},
    ];

    test('busca por SKU sin ceros a la izquierda', () {
      final out = SgaOrderLipasamLogic.searchLines(lines, '1211368');
      expect(out.single['TXZ01'], 'FILTRO ACEITE');
    });

    test('busca por nombre sin distinguir mayúsculas', () {
      final out = SgaOrderLipasamLogic.searchLines(lines, 'freno');
      expect(out.single['MATNR'], '000000000001300001');
    });

    test('búsqueda vacía devuelve todas', () {
      expect(SgaOrderLipasamLogic.searchLines(lines, '  ').length, 2);
    });
  });
}
