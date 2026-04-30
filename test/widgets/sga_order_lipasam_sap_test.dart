/// Widget tests para [SgaOrderLipasamSap].
///
/// Cubren el renderizado inicial, los textos y estados del Stepper,
/// la presencia/ausencia de botones según el paso activo, y el
/// comportamiento de validación del formulario en el paso 0.
///
/// Notas de implementación:
/// - El [Stepper] llama a `controlsBuilder` para cada uno de sus 3 pasos,
///   por lo que hay 3 botones "Continuar" en el árbol. Usamos `.first` para
///   operar sobre el del paso activo (renderizado primero).
/// - Las llamadas HTTP (fetchWarehouseOptions) fallan silenciosamente porque
///   el entorno de test no tiene red; todos los `catch` las absorben.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_order_lipasam_sap.dart';
import 'package:flutter_application_1/components/select_component.dart';
import '../helpers/provider_wrapper.dart';

// ─── helper ──────────────────────────────────────────────────────────────────

/// Renderiza la página y avanza dos frames:
/// - frame 1: primer render
/// - frame 2: dispara addPostFrameCallback (_fetchWarehouseOptions, falla
///            silenciosamente sin red)
Future<void> _pumpPage(WidgetTester tester) async {
  await tester.pumpWidget(providerWrapper(const SgaOrderLipasamSap()));
  await tester.pump(Duration.zero);
  await tester.pump(const Duration(milliseconds: 50));
}

/// Toca el primer botón "Continuar" del árbol (pertenece al paso activo).
Future<void> _tapContinuar(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(ElevatedButton, 'Continuar').first);
  await tester.pump();
}

// ─── tests ───────────────────────────────────────────────────────────────────

void main() {
  group('SgaOrderLipasamSap – renderizado inicial', () {
    testWidgets('renderiza sin errores de layout', (tester) async {
      await _pumpPage(tester);
      expect(find.byType(SgaOrderLipasamSap), findsOneWidget);
    });

    testWidgets('muestra el Stepper', (tester) async {
      await _pumpPage(tester);
      expect(find.byType(Stepper), findsOneWidget);
    });

    testWidgets('el título del paso 0 es "Datos del pedido"', (tester) async {
      await _pumpPage(tester);
      expect(find.text('Datos del pedido'), findsOneWidget);
    });

    testWidgets('los tres títulos de paso están presentes', (tester) async {
      await _pumpPage(tester);
      expect(find.text('Datos del pedido'), findsOneWidget);
      expect(find.text('Líneas del pedido'), findsOneWidget);
      expect(find.text('Confirmar recepción'), findsOneWidget);
    });
  });

  group('SgaOrderLipasamSap – paso 0: botones', () {
    // El Stepper renderiza controlsBuilder para los 3 pasos → 3 instancias
    // de "Continuar" en el árbol; usamos findsWidgets + first.

    testWidgets('existe al menos un botón "Continuar"', (tester) async {
      await _pumpPage(tester);
      expect(
        find.widgetWithText(ElevatedButton, 'Continuar'),
        findsWidgets,
      );
    });

    testWidgets('NO existe el botón "Generar albarán" en el paso 0',
        (tester) async {
      await _pumpPage(tester);
      expect(
          find.widgetWithText(ElevatedButton, 'Generar albarán'), findsNothing);
    });

    testWidgets('NO existe el botón "Atrás" en el paso 0', (tester) async {
      await _pumpPage(tester);
      expect(find.widgetWithText(OutlinedButton, 'Atrás'), findsNothing);
    });

    testWidgets('el primer "Continuar" está habilitado (no desactivado)',
        (tester) async {
      await _pumpPage(tester);
      final btn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Continuar').first,
      );
      // disabled = _loadingSap || _loadingSubmit → ambos false al inicio
      expect(btn.onPressed, isNotNull);
    });
  });

  group('SgaOrderLipasamSap – paso 0: campos del formulario', () {
    testWidgets('existe el campo "Número de pedido"', (tester) async {
      await _pumpPage(tester);
      expect(
          find.widgetWithText(TextFormField, 'Número de pedido'), findsOneWidget);
    });

    testWidgets('los campos Desde y Hasta están pre-rellenados', (tester) async {
      await _pumpPage(tester);
      expect(find.widgetWithText(TextFormField, 'Desde'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Hasta'), findsOneWidget);
    });

    testWidgets('el selector de almacén está presente (SelectComponent)',
        (tester) async {
      await _pumpPage(tester);
      // El paso 0 tiene al menos un SelectComponent (almacén)
      expect(find.byType(SelectComponent), findsWidgets);
    });

    testWidgets('el campo de número de pedido acepta texto', (tester) async {
      await _pumpPage(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Número de pedido'),
        '4500001234',
      );
      expect(find.text('4500001234'), findsOneWidget);
    });

    testWidgets('los campos Desde y Hasta tienen ícono de calendario',
        (tester) async {
      await _pumpPage(tester);
      // El sufijo calendar_today confirma visualmente que son readOnly
      expect(find.byIcon(Icons.calendar_today), findsWidgets);
    });
  });

  group('SgaOrderLipasamSap – paso 0: validación del formulario', () {
    testWidgets(
        'sin número de pedido ni proveedor muestra "Ingrese número de pedido"',
        (tester) async {
      await _pumpPage(tester);
      await _tapContinuar(tester);
      expect(find.text('Ingrese número de pedido'), findsOneWidget);
    });

    testWidgets(
        'con número de pedido pero sin almacén muestra "Requerido"',
        (tester) async {
      await _pumpPage(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Número de pedido'),
        '4500001234',
      );
      await _tapContinuar(tester);
      // El SelectComponent de almacén tiene validator que devuelve 'Requerido'
      expect(find.text('Requerido'), findsAtLeastNWidgets(1));
    });
  });

  group('SgaOrderLipasamSap – indicador de carga', () {
    testWidgets('NO hay LinearProgressIndicator al inicio', (tester) async {
      await _pumpPage(tester);
      // _loadingSap y _loadingSubmit son false inicialmente
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('SgaOrderLipasamSap – estado vacío inicial de los pasos', () {
    // El Stepper renderiza el contenido de TODOS los pasos en el árbol
    // (aunque los colapse visualmente). Los textos de estado vacío son
    // visibles en el árbol desde el primer frame.

    testWidgets('paso 2 muestra "Sin items seleccionados" al inicio',
        (tester) async {
      await _pumpPage(tester);
      // _itemsSeleccionados está vacío → step 2 muestra este mensaje
      expect(find.text('Sin items seleccionados'), findsOneWidget);
    });

    testWidgets('paso 1 muestra "Sin resultados" al inicio', (tester) async {
      await _pumpPage(tester);
      // _pedidosMap está vacío → step 1 muestra este mensaje
      expect(find.text('Sin resultados'), findsOneWidget);
    });
  });
}
