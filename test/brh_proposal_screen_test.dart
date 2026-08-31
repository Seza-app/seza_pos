import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/screens/app_modules.dart';

void main() {
  testWidgets('proposal screen identifies BRH collaboration as proposed', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SezaPayNationalProposalScreen()),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('SezaPay — Digital Payment Infrastructure for Haiti'),
      findsOneWidget,
    );
    expect(
      find.textContaining('not represented as BRH-approved'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text(
        'Proposed Collaboration with the Banque de la République d’Haïti',
      ),
      250,
    );
    expect(
      find.text(
        'Proposed Collaboration with the Banque de la République d’Haïti',
      ),
      findsOneWidget,
    );
  });
}
