import 'package:flutter/material.dart' show FilledButton, Icons, Key, ListView;
import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/main.dart';
import 'package:seza_pos/product/product_identity.dart';
import 'package:seza_pos/services/seza_api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('the configured build selects a canonical product identity', () {
    if (configuredSezaProduct == SezaProduct.sezaPayMerchant) {
      expect(configuredSezaProduct.displayName, 'SezaPay');
      expect(configuredSezaProduct.isMerchantProduct, isTrue);
    } else {
      expect(configuredSezaProduct.displayName, 'Sezarea');
      expect(configuredSezaProduct.isMerchantProduct, isFalse);
    }
  });

  test('Sezarea is a distinct consumer product identity', () {
    expect(SezaProduct.sezaReaConsumer.displayName, 'Sezarea');
    expect(SezaProduct.sezaReaConsumer.audience, 'Consumers and customers');
    expect(SezaProduct.sezaReaConsumer.isMerchantProduct, isFalse);
  });

  testWidgets('Sezarea exposes consumer content and no merchant POS controls', (
    tester,
  ) async {
    await tester.pumpWidget(const SezaReaApp());

    expect(find.text('Sezarea'), findsOneWidget);
    expect(find.text('CLIENT ANONYME'), findsOneWidget);
    expect(
      find.text('Comment pouvons-nous\nvous aider aujourd’hui ?'),
      findsNothing,
    );
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
    expect(find.byKey(const Key('sezarea-home-flip-card')), findsOneWidget);
    expect(find.text('CARTE NON ÉMISE', skipOffstage: false), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Available balance'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('Available balance'), findsOneWidget);
    expect(find.text('NON CONNECTÉ'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Pay'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('Pay'), findsOneWidget);
    expect(find.text('Digital\ncard'), findsOneWidget);
    expect(find.text('Compte-Entreprise'), findsNothing);
    expect(find.text('Conformité & Sécurité'), findsNothing);
    expect(find.text('Merchant Payment'), findsNothing);
  });

  testWidgets(
    'Sezarea extends its existing Card destination without a fake issued card',
    (tester) async {
      await tester.pumpWidget(const SezaReaApp());
      await tester.tap(find.text('Carte'));
      await tester.pumpAndSettle();

      expect(find.text('Digital card'), findsOneWidget);
      expect(find.text('CARTE NON ÉMISE'), findsOneWidget);
      final flipCard = find.byKey(const Key('sezarea-card-page-flip-card'));
      await tester.ensureVisible(flipCard);
      await tester.pumpAndSettle();
      await tester.tap(flipCard);
      await tester.pumpAndSettle();
      expect(find.text('CVV  •••'), findsOneWidget);
      expect(
        find.text(
          'Aucune donnée de carte réelle avant émission par un programme autorisé.',
        ),
        findsOneWidget,
      );
      expect(find.text('Compte-Entreprise'), findsNothing);
      expect(find.text('Conformité & Sécurité'), findsNothing);
    },
  );

  testWidgets(
    'Accumulation is a consumer funding flow connected from Accueil',
    (tester) async {
      await tester.pumpWidget(const SezaReaApp());
      final homeList = find.byType(ListView).first;
      await tester.dragUntilVisible(
        find.text('Accumulation'),
        homeList,
        const Offset(0, -300),
      );
      await tester.tap(find.text('Accumulation'));
      await tester.pumpAndSettle();

      final page = find.byKey(const Key('sezarea-accumulation-page'));
      expect(page, findsOneWidget);
      expect(find.text('Vos soldes'), findsOneWidget);
      expect(find.text(r'$0.00'), findsOneWidget);
      expect(find.text('HTG 0.00'), findsOneWidget);
      expect(find.text('Banque / Carte'), findsOneWidget);
      expect(find.text('MonCash'), findsOneWidget);
      expect(find.text('Compte-Entreprise'), findsNothing);
      expect(find.text('Merchant Payment'), findsNothing);
      await tester.tap(find.text('Banque / Carte'));
      await tester.pump();

      await tester.dragUntilVisible(
        find.text('Transfert d’un autre utilisateur Sezarea'),
        page,
        const Offset(0, -300),
      );
      expect(find.text('NatCash'), findsOneWidget);
      expect(find.text('Espèces / Agent'), findsOneWidget);
      await tester.dragUntilVisible(
        find.byKey(const Key('accumulation-amount-field')),
        page,
        const Offset(0, -300),
      );
      await tester.enterText(
        find.byKey(const Key('accumulation-amount-field')),
        '25.00',
      );
      await tester.pump();
      await tester.dragUntilVisible(
        find.byKey(const Key('accumulation-continue-button')),
        page,
        const Offset(0, -300),
      );
      final continueButton = tester.widget<FilledButton>(
        find.byKey(const Key('accumulation-continue-button')),
      );
      expect(continueButton.onPressed, isNotNull);
      expect(find.text('Fourni avant confirmation'), findsOneWidget);
      expect(find.text('Calculés avant autorisation'), findsOneWidget);

      await tester.dragUntilVisible(
        find.byKey(const Key('accumulation-back-button')),
        page,
        const Offset(0, 300),
      );
      await tester.tap(find.byKey(const Key('accumulation-back-button')));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.text('Sezarea'), findsOneWidget);
    },
  );

  testWidgets('the preserved merchant build is branded SezaPay', (
    tester,
  ) async {
    await tester.pumpWidget(const SezaPosApp(startSezaOs: false));
    await tester.pumpAndSettle();
    expect(find.text('SezaPay'), findsOneWidget);
    expect(find.text('Compte-Entreprise'), findsOneWidget);
    expect(find.text('CLIENT ANONYME'), findsNothing);
    expect(find.byKey(const Key('sezarea-home-flip-card')), findsNothing);
  });

  test('the shared API configuration remains product-neutral', () {
    expect(SezaApiClient.defaultBaseUrl, 'https://api.seza.cash');
  });
}
