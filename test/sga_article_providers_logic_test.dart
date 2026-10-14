/// Tests unitarios para [SgaArticleProvidersLogic].
///
/// Cubre: id de artículo de la línea, parseo de listas y de la búsqueda en
/// SAP, endpoints por `source` (sap/sga no se mezclan), anti-caché,
/// payloads, validación del código y resolución de rutas de imagen.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_article_providers_logic.dart';

typedef L = SgaArticleProvidersLogic;

void main() {
  group('articleId', () {
    test('usa article_id si viene', () {
      expect(L.articleId({'article_id': 87}), 87);
    });
    test('cae a article.id', () {
      expect(
          L.articleId({
            'article': {'id': 5}
          }),
          5);
    });
    test('null si no hay artículo', () {
      expect(L.articleId({}), isNull);
    });
  });

  group('parseList', () {
    test('lista plana', () {
      expect(
          L.parseList([
            {'a': 1},
            'x',
            {'a': 2}
          ]).length,
          2);
    });
    test('envuelta en data', () {
      expect(
          L.parseList({
            'success': true,
            'data': [
              {'pivot_id': 1}
            ]
          }).first['pivot_id'],
          1);
    });
    test('forma desconocida → vacía', () {
      expect(L.parseList(null), isEmpty);
      expect(L.parseList({'data': 'x'}), isEmpty);
    });
  });

  group('parseSapProviders', () {
    test('lee data.proveedores', () {
      final r = L.parseSapProviders({
        'success': true,
        'data': {
          'proveedores': [
            {'LIFNR': '0000100234', 'NAME1': 'SUR'}
          ]
        }
      });
      expect(r.single['LIFNR'], '0000100234');
    });
    test('vacío si no hay proveedores', () {
      expect(L.parseSapProviders({'data': {}}), isEmpty);
    });
  });

  group('endpoints', () {
    test('códigos según source', () {
      expect(L.codesUrl('sap'), 'api/v1/sga/articles/provider-codes');
      expect(L.codesUrl('sga'), 'api/v1/sga/articles/sga-provider-codes');
      expect(
          L.deleteCodeUrl('sap', 88), 'api/v1/sga/articles/provider-codes/88');
      expect(L.deleteCodeUrl('sga', 9),
          'api/v1/sga/articles/sga-provider-codes/9');
    });
    test('desasociar usa provider_id', () {
      expect(
          L.detachProviderUrl(87, 33), 'api/v1/sga/articles/87/providers/33');
    });
    test('listas con parámetro anti-caché', () {
      expect(L.providersUrl(87), 'api/v1/sga/articles/87/providers');
      expect(L.providersUrl(87, nowMs: 123),
          'api/v1/sga/articles/87/providers?_=123');
      expect(L.referenceImagesUrl(87, nowMs: 5),
          'api/v1/sga/articles/87/reference-images?_=5');
    });
    test('sga y sap admiten fotos, cada uno con su endpoint', () {
      expect(L.supportsPhotos('sga'), isTrue);
      expect(L.supportsPhotos('sap'), isTrue);
      expect(L.supportsPhotos(null), isFalse);
      expect(L.providerPhotosUrl('sga'),
          'api/v1/sga/articles/sga-provider-photos');
      expect(L.providerPhotosUrl('sap'), 'api/v1/sga/articles/provider-photos');
      expect(L.deleteProviderPhotoUrl('sap', 9),
          'api/v1/sga/articles/provider-photos/9');
    });
    test('alta de proveedor SGA: payload y validación', () {
      expect(
          L.buildSgaProviderPayload(
              businessName: '  Ferretería Sur ', cifNif: 'B123', email: ''),
          {
            'business_name': 'Ferretería Sur',
            'is_active': true,
            'cif_nif': 'B123'
          });
      expect(L.validateBusinessName('  '), isNotNull);
      expect(L.validateBusinessName('X'), isNull);
      expect(L.validateOptionalEmail(''), isNull);
      expect(L.validateOptionalEmail('a@b.es'), isNull);
      expect(L.validateOptionalEmail('a@b'), isNotNull);
    });
  });

  group('payloads', () {
    test('asociar', () {
      expect(L.buildAssociatePayload(source: 'sap', providerId: 33),
          {'source': 'sap', 'provider_id': 33});
    });
    test('búsqueda SAP omite vacíos', () {
      expect(
          L.buildSapSearchPayload(nombre: ' sur ', nif: ''), {'nombre': 'sur'});
      expect(L.buildSapSearchPayload(), isEmpty);
    });
  });

  group('validateCode', () {
    test('obligatorio', () {
      expect(L.validateCode('  '), isNotNull);
      expect(L.validateCode(null), isNotNull);
    });
    test('máximo 500', () {
      expect(L.validateCode('a' * 501), isNotNull);
      expect(L.validateCode('8412345678905'), isNull);
    });
  });

  group('resolveImageUrl', () {
    const base = 'https://demo.tenant.preprod-dynamic.getassets-e.com/';
    test('relativa → prefijo del tenant', () {
      expect(L.resolveImageUrl('storage/a.jpg', base), '${base}storage/a.jpg');
      expect(L.resolveImageUrl('/storage/a.jpg', base), '${base}storage/a.jpg');
    });
    test('absoluta se respeta', () {
      expect(L.resolveImageUrl('https://x/y.jpg', base), 'https://x/y.jpg');
    });
    test('vacía o no string → null', () {
      expect(L.resolveImageUrl('', base), isNull);
      expect(L.resolveImageUrl(null, base), isNull);
    });
  });

  group('mainPhoto', () {
    test('lista vacía → null', () {
      expect(L.mainPhoto([]), isNull);
    });

    test('prioriza la marcada is_main', () {
      final photos = [
        {'id': 1, 'sort_order': 0, 'is_main': false},
        {'id': 2, 'sort_order': 1, 'is_main': true},
      ];
      expect(L.mainPhoto(photos)?['id'], 2);
    });

    test('acepta is_main como 1', () {
      final photos = [
        {'id': 1},
        {'id': 2, 'is_main': 1},
      ];
      expect(L.mainPhoto(photos)?['id'], 2);
    });

    test('sin is_main usa el menor sort_order', () {
      final photos = [
        {'id': 1, 'sort_order': 3},
        {'id': 2, 'sort_order': 0},
      ];
      expect(L.mainPhoto(photos)?['id'], 2);
    });

    test('sin is_main ni sort_order usa la primera', () {
      final photos = [
        {'id': 5},
        {'id': 6},
      ];
      expect(L.mainPhoto(photos)?['id'], 5);
    });
  });
}
