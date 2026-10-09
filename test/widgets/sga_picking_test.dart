/// Widget tests para [SgaPicking].
///
/// La página tiene:
/// - Filtro de tipo: "Consumo interno" (default) / "Traslado"
/// - Stepper de 2 pasos
/// - Paso 0: selector de almacén + lista de órdenes
/// - Botón "Actualizar" desactivado hasta que se seleccione almacén
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_picking.dart';
import '../helpers/provider_wrapper.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';

Future<void> _pump(WidgetTester t) async {
  await t.pumpWidget(providerWrapper(const SgaPicking()));
  await t.pump(Duration.zero);
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  group('SgaPicking – renderizado inicial', () {
    testWidgets('renderiza sin errores', (t) async {
      await _pump(t);
      expect(find.byType(SgaPicking), findsOneWidget);
    });

    testWidgets('muestra el Stepper', (t) async {
      await _pump(t);
      expect(find.byType(Stepper), findsOneWidget);
    });

    testWidgets('no muestra LinearProgressIndicator al inicio', (t) async {
      await _pump(t);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('SgaPicking – selector de tipo', () {
    testWidgets('muestra la tarjeta "Consumo interno"', (t) async {
      await _pump(t);
      expect(find.text('Consumo interno'), findsOneWidget);
    });

    testWidgets('muestra la tarjeta "Traslado"', (t) async {
      await _pump(t);
      expect(find.text('Traslado'), findsOneWidget);
    });

    testWidgets(
        'subtítulo "Retirar del almacén" visible (consumo seleccionado)',
        (t) async {
      await _pump(t);
      expect(find.text('Retirar del almacén'), findsOneWidget);
    });
  });

  group('SgaPicking – paso 0', () {
    testWidgets('título "Órdenes de consumo" visible por defecto', (t) async {
      await _pump(t);
      expect(find.text('Órdenes de consumo'), findsOneWidget);
    });

    testWidgets('botón "Actualizar" desactivado sin almacén seleccionado',
        (t) async {
      await _pump(t);
      // outPressed = (_loadingOrders || _selectedWarehouse == null) ? null : ...
      // OutlinedButton.icon hereda de ButtonStyleButton
      final btnFinder = find.ancestor(
        of: find.text('Actualizar'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      expect(btnFinder, findsWidgets);
      final btn = t.widget<ButtonStyleButton>(btnFinder.first);
      expect(btn.onPressed, isNull);
    });

    testWidgets(
        'sin almacenes asignados muestra el aviso de alta como usuario de almacén',
        (t) async {
      await _pump(t);
      expect(find.text(kSgaNoWarehouseMessage), findsOneWidget);
    });
  });

  group('SgaPicking – paso 1 (vacío)', () {
    testWidgets('título "Picking" en el árbol del Stepper', (t) async {
      await _pump(t);
      // El Stepper renderiza todos los pasos; el paso 1 tiene título "Picking"
      expect(find.text('Picking'), findsWidgets);
    });
  });

  group('SgaPicking – cambio a Traslado', () {
    testWidgets('al pulsar "Traslado" aparece "Entre almacenes"', (t) async {
      await _pump(t);
      await t.tap(find.text('Traslado'));
      await t.pump();
      expect(find.text('Entre almacenes'), findsOneWidget);
    });

    testWidgets(
        'al pulsar "Traslado" el título del paso cambia a "Órdenes de traslado"',
        (t) async {
      await _pump(t);
      await t.tap(find.text('Traslado'));
      await t.pump();
      expect(find.text('Órdenes de traslado'), findsOneWidget);
    });
  });
}
