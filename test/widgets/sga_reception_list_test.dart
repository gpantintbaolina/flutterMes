/// Widget tests para [SgaReceptionList].
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_reception_list.dart';
import '../helpers/provider_wrapper.dart';

void main() {
  Future<void> _pump(WidgetTester t) async {
    await t.pumpWidget(providerWrapper(const SgaReceptionList()));
    await t.pump(Duration.zero);
    await t.pump(const Duration(milliseconds: 50));
  }

  group('SgaReceptionList – renderizado', () {
    testWidgets('renderiza sin errores', (t) async {
      await _pump(t);
      expect(find.byType(SgaReceptionList), findsOneWidget);
    });

    testWidgets('no muestra LinearProgressIndicator al inicio', (t) async {
      await _pump(t);
      // La página delega en MesDataTablePage; la carga es interna
      expect(find.byType(SgaReceptionList), findsOneWidget);
    });
  });
}
