/// Widget tests para [SgaAlbaranForm].
///
/// La página recibe productos como parámetros → los tests pasan listas vacías
/// y con datos para cubrir ambos estados iniciales.
///
/// Comportamiento clave del Stepper:
/// - Renderiza el contenido de TODOS los pasos → textos de pasos inactivos
///   están en el árbol aunque estén colapsados visualmente.
/// - "Continuar" SOLO aparece cuando `_canContinue()` es true
///   (packagingDamaged != null).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_albaran_form.dart';
import '../helpers/provider_wrapper.dart';

// ─── helpers ─────────────────────────────────────────────────────────────────

Widget _buildForm({List products = const [], Map<String, dynamic>? details}) {
  return providerWrapper(SgaAlbaranForm(
    idAlbaran: 'ALB-TEST-001',
    products: products,
    details: details,
  ));
}

Future<void> _pump(WidgetTester t,
    {List products = const [], Map<String, dynamic>? details}) async {
  await t.pumpWidget(_buildForm(products: products, details: details));
  await t.pump(Duration.zero);
  await t.pump(const Duration(milliseconds: 50));
}

// ─── tests ───────────────────────────────────────────────────────────────────

void main() {
  group('SgaAlbaranForm – renderizado inicial', () {
    testWidgets('renderiza sin errores', (t) async {
      await _pump(t);
      expect(find.byType(SgaAlbaranForm), findsOneWidget);
    });

    testWidgets('muestra el Stepper', (t) async {
      await _pump(t);
      expect(find.byType(Stepper), findsOneWidget);
    });

    testWidgets('título del paso 0 es "Estado del embalaje"', (t) async {
      await _pump(t);
      expect(find.text('Estado del embalaje'), findsOneWidget);
    });

    testWidgets('título del paso 1 "Revisión de productos" está en el árbol',
        (t) async {
      await _pump(t);
      // El Stepper renderiza todos los pasos
      expect(find.text('Revisión de productos'), findsOneWidget);
    });
  });

  group('SgaAlbaranForm – paso 0: opciones de embalaje', () {
    testWidgets('muestra la opción "Sí, hay daños"', (t) async {
      await _pump(t);
      expect(find.text('Sí, hay daños'), findsOneWidget);
    });

    testWidgets('muestra la opción "Sin daños"', (t) async {
      await _pump(t);
      expect(find.text('Sin daños'), findsOneWidget);
    });

    testWidgets('muestra la pregunta de embalaje', (t) async {
      await _pump(t);
      expect(
          find.text('¿Algún embalaje presenta golpes o deterioro?'),
          findsOneWidget);
    });
  });

  group('SgaAlbaranForm – paso 0: botón Continuar', () {
    testWidgets(
        '"Continuar" NO aparece antes de elegir estado de embalaje', (t) async {
      await _pump(t);
      // _canContinue() = false cuando _packagingDamaged == null
      expect(find.widgetWithText(ElevatedButton, 'Continuar'), findsNothing);
    });

    testWidgets(
        '"Continuar" APARECE tras seleccionar "Sin daños"', (t) async {
      await _pump(t);
      await t.tap(find.text('Sin daños'));
      await t.pump();
      expect(find.widgetWithText(ElevatedButton, 'Continuar'), findsWidgets);
    });

    testWidgets(
        '"Continuar" APARECE tras seleccionar "Sí, hay daños"', (t) async {
      await _pump(t);
      await t.tap(find.text('Sí, hay daños'));
      await t.pump();
      expect(find.widgetWithText(ElevatedButton, 'Continuar'), findsWidgets);
    });
  });

  group('SgaAlbaranForm – paso 0: sección de fotos', () {
    testWidgets(
        'sección de fotografías NO aparece cuando no hay daños', (t) async {
      await _pump(t);
      await t.tap(find.text('Sin daños'));
      await t.pump();
      expect(find.text('Fotografías del daño'), findsNothing);
    });

    testWidgets(
        'sección de fotografías APARECE cuando hay daños', (t) async {
      await _pump(t);
      await t.tap(find.text('Sí, hay daños'));
      await t.pump();
      expect(find.text('Fotografías del daño'), findsOneWidget);
    });

    testWidgets(
        'botón "Tomar foto" aparece cuando se selecciona daño', (t) async {
      await _pump(t);
      await t.tap(find.text('Sí, hay daños'));
      await t.pump();
      // OutlinedButton.icon no es encontrado por widgetWithText; buscamos el texto
      expect(find.text('Tomar foto'), findsOneWidget);
    });
  });

  group('SgaAlbaranForm – paso 0: botón Anterior', () {
    testWidgets('NO muestra botón "Anterior" en el paso 0', (t) async {
      await _pump(t);
      expect(find.widgetWithText(OutlinedButton, 'Anterior'), findsNothing);
    });
  });

  group('SgaAlbaranForm – con productos cargados', () {
    testWidgets(
        'paso 1 muestra "Todos los productos han sido procesados" cuando no quedan pendientes',
        (t) async {
      // Products vacíos → _selectedProductos vacío → muestra ese mensaje
      await _pump(t);
      expect(find.text('Todos los productos han sido procesados'),
          findsOneWidget);
    });

    testWidgets('muestra los productos en el paso 1 cuando se proveen',
        (t) async {
      final products = [
        {
          'id': 1,
          'short_desc': 'Artículo de prueba',
          'quantity_validated': 2,
          'unit_price': 5.0,
          'unit_measure': 'UN',
          'sku_code': 'SKU-001',
          'article_id': 1,
        }
      ];
      await _pump(t, products: products);
      // El producto se mapea en initState → debe aparecer el nombre
      expect(find.text('Artículo de prueba'), findsWidgets);
    });
  });
}
