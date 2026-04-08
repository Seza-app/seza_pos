import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/main.dart';

void main() {
  testWidgets('app boots to login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SezaPosApp());
    await tester.pumpAndSettle();

    expect(find.text('SezaPay'), findsOneWidget);
    expect(find.text('Code d’accès'), findsOneWidget);
    expect(find.text('PIN / Mot de passe'), findsOneWidget);
  });
}
