import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('app boots to login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SezaPosApp(startSezaOs: false));
    await tester.pumpAndSettle();

    expect(find.text('SezaPay'), findsOneWidget);
    expect(find.text('Code d’accès'), findsOneWidget);
    expect(find.text('PIN / Mot de passe'), findsOneWidget);
  });

  testWidgets('login form accepts access code and PIN input', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SezaPosApp(startSezaOs: false));
    await tester.pumpAndSettle();

    final accessCodeField = find.byKey(
      const ValueKey('login_access_code_field'),
    );
    final pinField = find.byKey(const ValueKey('login_pin_field'));

    await tester.enterText(accessCodeField, 'Seza-001');
    await tester.enterText(pinField, '1234');
    await tester.pump();

    expect(find.text('Seza-001'), findsOneWidget);
    expect(find.text('1234'), findsOneWidget);
  });
}
