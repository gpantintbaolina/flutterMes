/// Widget tests para [SgaTransferArticleQr].
///
/// La página arranca en modo "pegar" (introducir ID manualmente), lo que
/// evita cargar el widget [QRView] que requiere cámara real.
/// No se prueban flujos que cambien al modo "escanear" para no depender
/// de la cámara en el entorno de tests.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_transfer_article_qr.dart';
import '../helpers/provider_wrapper.dart';

Future<void> _pump(WidgetTester t) async {
  await t.pumpWidget(providerWrapper(const SgaTransferArticleQr()));
  await t.pump(Duration.zero);
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  group('SgaTransferArticleQr – renderizado inicial', () {
    testWidgets('renderiza sin errores (modo pegar, sin cámara)', (t) async {
      await _pump(t);
      expect(find.byType(SgaTransferArticleQr), findsOneWidget);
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

  group('SgaTransferArticleQr – paso 0: selector de modo', () {
    testWidgets('muestra la tarjeta "Pegar ID"', (t) async {
      await _pump(t);
      expect(find.text('Pegar ID'), findsOneWidget);
    });

    testWidgets('muestra la tarjeta "Escanear QR"', (t) async {
      await _pump(t);
      expect(find.text('Escanear QR'), findsOneWidget);
    });

    testWidgets('subtítulo "Introducir manualmente" visible', (t) async {
      await _pump(t);
      expect(find.text('Introducir manualmente'), findsOneWidget);
    });
  });

  group('SgaTransferArticleQr – paso 0: modo pegar', () {
    testWidgets('muestra el campo "ID de transferencia"', (t) async {
      await _pump(t);
      expect(find.widgetWithText(TextFormField, 'ID de transferencia'),
          findsOneWidget);
    });

    testWidgets('el campo acepta texto', (t) async {
      await _pump(t);
      await t.enterText(
        find.widgetWithText(TextFormField, 'ID de transferencia'),
        'UUID-TEST-123',
      );
      expect(find.text('UUID-TEST-123'), findsOneWidget);
    });

    testWidgets('"Continuar" está habilitado en modo pegar (no cargando)',
        (t) async {
      await _pump(t);
      // onPressed = _loading ? null : _validateAndNext → _loading=false → habilitado
      final btn = t.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Continuar').first,
      );
      expect(btn.onPressed, isNotNull);
    });
  });

  group('SgaTransferArticleQr – título del paso 0', () {
    testWidgets('título "Identificar transferencia" visible', (t) async {
      await _pump(t);
      expect(find.text('Identificar transferencia'), findsOneWidget);
    });

    testWidgets('título del paso 1 "Validación" en el árbol', (t) async {
      await _pump(t);
      // El Stepper renderiza el contenido de ambos pasos
      expect(find.text('Validación'), findsOneWidget);
    });
  });
}
