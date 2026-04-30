/// Widget tests para [SgaEntryOutList].
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/pages/sga_entry_out_list.dart';
import '../helpers/provider_wrapper.dart';

void main() {
  Future<void> _pump(WidgetTester t) async {
    await t.pumpWidget(providerWrapper(const SgaEntryOutList()));
    await t.pump(Duration.zero);
    await t.pump(const Duration(milliseconds: 50));
  }

  group('SgaEntryOutList – renderizado', () {
    testWidgets('renderiza sin errores', (t) async {
      await _pump(t);
      expect(find.byType(SgaEntryOutList), findsOneWidget);
    });
  });
}
