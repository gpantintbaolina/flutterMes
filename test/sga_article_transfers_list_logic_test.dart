/// Tests unitarios para [SgaArticleTransfersListLogic].
///
/// Cubre: transformación del traslado agrupado de la API a columnas de tabla,
/// resumen de artículos, líneas del detalle y extracción del ID de transferencia.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_article_transfers_list_logic.dart';

void main() {
  group('SgaArticleTransfersListLogic.formatElement', () {
    test('mapea un traslado agrupado', () {
      final element = {
        'id': 7,
        'group_uuid': 'UUID-001',
        'lines_count': 2,
        'total_quantity': 15,
        'articles': ['Cable UTP', 'Kit: Mantenimiento'],
        'warehouse_from': {'id': 1, 'name': 'Central'},
        'warehouse_to': {'id': 2, 'name': 'Norte'},
        'responsible': {'fullName': 'Juan García'},
        'transfer_date': '2024-06-15',
      };
      final r = SgaArticleTransfersListLogic.formatElement(element);

      expect(r['gp_id'], 7);
      expect(r['ID transferencia'], 'UUID-001');
      expect(r['Artículos'], 'Cable UTP, Kit: Mantenimiento');
      expect(r['Líneas'], 2);
      expect(r['Cantidad enviada'], 15);
      expect(r['Origen'], 'Central');
      expect(r['Destino'], 'Norte');
      expect(r['Usuario que envió'], 'Juan García');
      expect(r['Fecha de envío'], '2024-06-15');
      expect(r['Estado'], 'En proceso');
    });

    test('element null → campos vacíos excepto Estado', () {
      final r = SgaArticleTransfersListLogic.formatElement(null);
      expect(r['gp_id'], '');
      expect(r['ID transferencia'], '');
      expect(r['Artículos'], '');
      expect(r['Líneas'], '');
      expect(r['Cantidad enviada'], '');
      expect(r['Origen'], '');
      expect(r['Destino'], '');
      expect(r['Usuario que envió'], '');
      expect(r['Fecha de envío'], '');
      expect(r['Estado'], 'En proceso');
    });
  });

  group('SgaArticleTransfersListLogic.articlesSummary', () {
    test('hasta 3 nombres se muestran todos', () {
      expect(
          SgaArticleTransfersListLogic.articlesSummary({
            'articles': ['A', 'B', 'C']
          }),
          'A, B, C');
    });

    test('más de 3 resume con +N', () {
      expect(
          SgaArticleTransfersListLogic.articlesSummary({
            'articles': ['A', 'B', 'C', 'D', 'E']
          }),
          'A, B, C +2');
    });

    test('ignora nulos y vacíos', () {
      expect(
          SgaArticleTransfersListLogic.articlesSummary({
            'articles': [null, '', 'A']
          }),
          'A');
    });
  });

  group('SgaArticleTransfersListLogic.lines', () {
    test('devuelve las líneas del traslado', () {
      final lines = SgaArticleTransfersListLogic.lines({
        'lines': [
          {'id': 1, 'name': 'A', 'quantity': 3},
          {'id': 2, 'name': 'B', 'quantity': 4},
        ]
      });
      expect(lines.length, 2);
      expect(lines[1]['name'], 'B');
    });

    test('sin líneas → lista vacía', () {
      expect(SgaArticleTransfersListLogic.lines(null), isEmpty);
      expect(SgaArticleTransfersListLogic.lines({'lines': null}), isEmpty);
    });
  });

  group('SgaArticleTransfersListLogic.getTransferId', () {
    test('devuelve el ID', () {
      expect(
          SgaArticleTransfersListLogic.getTransferId(
              {'ID transferencia': 'UUID-9'}),
          'UUID-9');
    });

    test('null → cadena vacía', () {
      expect(SgaArticleTransfersListLogic.getTransferId(null), '');
    });
  });
}
