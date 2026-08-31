import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/screens/app_modules.dart';

void main() {
  test('Kanbizz parses a savings group and its payout order', () {
    final snapshot = KanbizzSnapshot.fromJson({
      'groups': [
        {
          'groupCode': 'KBZ-DEMO',
          'name': 'Sol Fanmi',
          'contributionAmountHTG': 5000,
          'frequency': 'weekly',
          'currentCycle': 2,
          'payoutPosition': 2,
          'paidMemberCount': 1,
          'collectedHTG': 5000,
          'members': [
            {'id': 1, 'name': 'Marie', 'payoutPosition': 1},
            {'id': 2, 'name': 'Jean', 'payoutPosition': 2},
          ],
        },
      ],
      'contributions': [],
    });

    expect(snapshot.groups.single.beneficiary?.name, 'Jean');
    expect(snapshot.groups.single.contributionAmountHTG, 5000);
    expect(snapshot.groups.single.paidMemberCount, 1);
  });

  testWidgets('Kanbizz is rendered as a group contribution service', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KanbizzScreen(
          resellerId: 'agent-demo',
          agentName: 'Agent Demo',
          gateway: const _FakeKanbizzGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kanbizz'), findsWidgets);
    expect(find.text('Sol Fanmi'), findsOneWidget);
    expect(find.textContaining('Cycle 2'), findsOneWidget);
    expect(find.text('Enregistrer une contribution'), findsOneWidget);
    expect(find.byKey(const Key('kanbizz-create-group')), findsOneWidget);
    expect(find.textContaining('USD'), findsNothing);
  });

  testWidgets('Sol Dijital is a distinct in-app savings experience', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KanbizzScreen(
          resellerId: 'agent-demo',
          agentName: 'Agent Demo',
          experience: KanbizzExperience.solDijital,
          gateway: const _FakeKanbizzGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sol Dijital'), findsWidgets);
    expect(
      find.textContaining('Collectez les cotisations du sol'),
      findsOneWidget,
    );
    expect(find.textContaining('USD'), findsNothing);
  });

  testWidgets('both services appear inside the SezaPay services grid', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(720, 1440));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: ServiceMenuScreen(
          resellerId: 'agent-demo',
          agentName: 'Agent Demo',
          accessCode: 'demo',
          token: 'token',
          sessionToken: 'session',
          canTransfer: false,
          serviceAccess: {'kanbizz': true},
          walletBalanceHTG: 0,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Topup'), findsOneWidget);
    expect(find.text('Carnet+'), findsOneWidget);
    expect(find.text('Kanbizz'), findsOneWidget);
    expect(find.text('Sol Dijital'), findsOneWidget);
  });
}

class _FakeKanbizzGateway implements KanbizzGateway {
  const _FakeKanbizzGateway();

  @override
  Future<KanbizzSnapshot> load() async => const KanbizzSnapshot(
    groups: [
      KanbizzGroup(
        groupCode: 'KBZ-DEMO',
        name: 'Sol Fanmi',
        contributionAmountHTG: 5000,
        frequency: 'weekly',
        currentCycle: 2,
        payoutPosition: 2,
        paidMemberCount: 1,
        collectedHTG: 5000,
        status: 'ACTIVE',
        members: [
          KanbizzMember(
            id: 1,
            name: 'Marie',
            phone: '50911111111',
            payoutPosition: 1,
            status: 'ACTIVE',
          ),
          KanbizzMember(
            id: 2,
            name: 'Jean',
            phone: '50922222222',
            payoutPosition: 2,
            status: 'ACTIVE',
          ),
        ],
      ),
    ],
    contributions: [],
  );

  @override
  Future<void> createGroup({
    required String name,
    required double contributionAmountHTG,
    required String frequency,
    required List<Map<String, String>> members,
  }) async {}

  @override
  Future<bool> recordContribution({
    required String groupCode,
    required int memberId,
    required double amountHTG,
    String note = '',
  }) async => false;
}
