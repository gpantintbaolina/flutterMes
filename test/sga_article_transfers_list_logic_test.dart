/// Tests unitarios para [SgaArticleTransfersListLogic].
///
/// Cubre: transformación del elemento de API a columnas de tabla y extracción
/// del ID de transferencia para el portapapeles.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_article_transfers_list_logic.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // formatElement
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaArticleTransfersListLogic.formatElement', () {
    test('mapea todos los campos correctamente', () {
      final element = {
        'id': 7,
        'group_uuid': 'UUID-001',
        'article': {'short_desc': 'Cable UTP'},
        'responsible': {'fullName': 'Juan García'},
        'quantity': 10,
        'transfer_date': '2024-06-15',
      };
      final result =
          SgaArticleTransfersListLogic.formatElement(element);

      expect(result['gp_id'], 7);
      expect(result['ID transferencia'], 'UUID-001');
      expect(result['Artículo'], 'Cable UTP');
      expect(result['Usuario que envió'], 'Juan García');
      expect(result['Cantidad enviada'], 10);
      expect(result['Fecha de envío'], '2024-06-15');
      expect(result['Estado'], 'En proceso');
    });

    test('estado siempre es "En proceso" independientemente del elemento', () {
      final result = SgaArticleTransfersListLogic.formatElement({});
      expect(result['Estado'], 'En proceso');
    });

    test('element null → todos los campos vacíos excepto Estado', () {
      final result = SgaArticleTransfersListLogic.formatElement(null);

      expect(result['gp_id'], '');
      expect(result['ID transferencia'], '');
      expect(result['Artículo'], '');
      expect(result['Usuario que envió'], '');
      expect(result['Cantidad enviada'], '');
      expect(result['Fecha de envío'], '');
      expect(result['Estado'], 'En proceso');
    });

    test('article null → Artículo vacío', () {
      final element = {'id': 1, 'article': null};
      final result = SgaArticleTransfersListLogic.formatElement(element);
      expect(result['Artículo'], '');
    });

    test('responsible null → Usuario que envió vacío', () {
      final element = {'id': 1, 'responsible': null};
      final result = SgaArticleTransfersListLogic.formatElement(element);
      expect(result['Usuario que envió'], '');
    });

    test('article sin short_desc → Artículo vacío', () {
      final element = {
        'article': {'sku_code': 'X'}
      };
      final result = SgaArticleTransfersListLogic.formatElement(element);
      expect(result['Artículo'], '');
    });

    test('responsible sin fullName → Usuario que envió vacío', () {
      final element = {
        'responsible': {'email': 'a@b.com'}
      };
      final result = SgaArticleTransfersListLogic.formatElement(element);
      expect(result['Usuario que envió'], '');
    });

    test('id ausente → gp_id es cadena vacía', () {
      final result = SgaArticleTransfersListLogic.formatElement({});
      expect(result['gp_id'], '');
    });

    test('group_uuid ausente → ID transferencia es cadena vacía', () {
      final result = SgaArticleTransfersListLogic.formatElement({});
      expect(result['ID transferencia'], '');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // getTransferId
  // ─────────────────────────────────────────────────────────────────────────
  group('SgaArticleTransfersListLogic.getTransferId', () {
    test('devuelve el ID cuando existe', () {
      final element = {'ID transferencia': 'UUID-XYZ'};
      expect(
          SgaArticleTransfersListLogic.getTransferId(element), 'UUID-XYZ');
    });

    test('devuelve cadena vacía cuando el campo está ausente', () {
      expect(SgaArticleTransfersListLogic.getTransferId({}), '');
    });

    test('devuelve cadena vacía con element null', () {
      expect(SgaArticleTransfersListLogic.getTransferId(null), '');
    });

    test('convierte valores numéricos a string', () {
      final element = {'ID transferencia': 42};
      expect(SgaArticleTransfersListLogic.getTransferId(element), '42');
    });
  });
}
