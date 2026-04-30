/// Widget tests para [SgaStockList].
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_stock_list.dart';
import '../helpers/provider_wrapper.dart';

void main() {
  Future<void> _pump(WidgetTester t) async {
    await t.pumpWidget(providerWrapper(const SgaStockList()));
    await t.pump(Duration.zero);
    await t.pump(const Duration(milliseconds: 50));
  }

  group('SgaStockList – renderizado', () {
    testWidgets('renderiza sin errores', (t) async {
      await _pump(t);
      expect(find.byType(SgaStockList), findsOneWidget);
    });
  });
}
