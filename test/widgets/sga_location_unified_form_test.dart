/// Widget tests para [SgaLocationUnifiedForm].
///
/// La página tiene:
/// - Selector de tipo: "Ubicación interna" (default) / "Cross Docking"
/// - Stepper de 3 pasos cuyo contenido se renderiza completo en el árbol
/// - Botón "Siguiente" desactivado mientras no haya almacén seleccionado
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_location_unified_form.dart';
import '../helpers/provider_wrapper.dart';

Future<void> _pump(WidgetTester t) async {
  await t.pumpWidget(providerWrapper(const SgaLocationUnifiedForm()));
  await t.pump(Duration.zero);
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  group('SgaLocationUnifiedForm – renderizado inicial', () {
    testWidgets('renderiza sin errores', (t) async {
      await _pump(t);
      expect(find.byType(SgaLocationUnifiedForm), findsOneWidget);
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

  group('SgaLocationUnifiedForm – selector de tipo', () {
    testWidgets('muestra la tarjeta "Ubicación interna"', (t) async {
      await _pump(t);
      expect(find.text('Ubicación interna'), findsOneWidget);
    });

    testWidgets('muestra la tarjeta "Cross Docking"', (t) async {
      await _pump(t);
      expect(find.text('Cross Docking'), findsOneWidget);
    });

    testWidgets(
        'el subtítulo "Mover dentro del almacén" está visible (interno seleccionado)',
        (t) async {
      await _pump(t);
      expect(find.text('Mover dentro del almacén'), findsOneWidget);
    });
  });

  group('SgaLocationUnifiedForm – paso 0 (interno)', () {
    testWidgets('título del paso 0 es "Almacén"', (t) async {
      await _pump(t);
      expect(find.text('Almacén'), findsAtLeastNWidgets(1));
    });

    testWidgets('"Siguiente" desactivado sin almacén seleccionado', (t) async {
      await _pump(t);
      // canStepContinue(0) = selectedWarehouse != null → false
      final btn = t.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Siguiente').first,
      );
      expect(btn.onPressed, isNull);
    });

    testWidgets('NO existe botón "Anterior" en el paso 0', (t) async {
      await _pump(t);
      expect(find.widgetWithText(OutlinedButton, 'Anterior'), findsNothing);
    });
  });

  group('SgaLocationUnifiedForm – estado vacío de los pasos', () {
    testWidgets(
        'paso 1 muestra "Sin resultados" al inicio (stocks vacíos)', (t) async {
      await _pump(t);
      expect(find.text('Sin resultados'), findsWidgets);
    });

    testWidgets(
        'paso 2 interno muestra "Sin artículos seleccionados" al inicio',
        (t) async {
      await _pump(t);
      expect(find.text('Sin artículos seleccionados'), findsOneWidget);
    });
  });

  group('SgaLocationUnifiedForm – cambio de tipo a Cross Docking', () {
    testWidgets('al pulsar Cross Docking aparece "Entre almacenes"', (t) async {
      await _pump(t);
      await t.tap(find.text('Cross Docking'));
      await t.pump();
      expect(find.text('Entre almacenes'), findsOneWidget);
    });

    testWidgets(
        'al pulsar Cross Docking el paso 0 cambia a "Almacén origen"',
        (t) async {
      await _pump(t);
      await t.tap(find.text('Cross Docking'));
      await t.pump();
      expect(find.text('Almacén origen'), findsAtLeastNWidgets(1));
    });
  });
}
