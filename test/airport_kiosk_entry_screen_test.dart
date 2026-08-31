import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/kiosk/sezarea_kiosk_flight_service.dart';
import 'package:seza_pos/screens/airport_kiosk_entry_screen.dart';
import 'package:seza_pos/screens/sezarea_kiosk_flight_board_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> startKiosk(WidgetTester tester) async {
    expect(find.byKey(const Key('sezarea-kiosk-screensaver')), findsOneWidget);
    expect(find.text('SEZAREA'), findsOneWidget);
    expect(find.text('KIOSK'), findsOneWidget);
    expect(find.text('TOUCHEZ POUR COMMENCER'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sezarea-kiosk-screensaver')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
  }

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.clearAllTestValues();
  });

  testWidgets('airport kiosk exposes all core integrations on first load', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MaterialApp(home: AirportKioskEntryScreen()));
    await tester.pump();
    await startKiosk(tester);

    expect(find.text('Sezarea Kiosk'), findsOneWidget);
    expect(find.text('Welcome to'), findsOneWidget);
    expect(find.text('Your smart airport companion'), findsOneWidget);
    expect(find.byKey(const Key('airport-location-control')), findsOneWidget);
    expect(find.text('Retrieve airport location'), findsOneWidget);
    expect(find.byKey(const Key('airport-reference-header')), findsOneWidget);
    expect(find.text('Port-au-Prince'), findsOneWidget);
    expect(find.byKey(const Key('airport-current-time')), findsOneWidget);
    expect(
      find.byKey(const Key('airport-flight-status-action')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('airport-esim-action')), findsOneWidget);
    expect(find.byKey(const Key('airport-top-up-action')), findsOneWidget);
    expect(find.text('Flight Status'), findsOneWidget);
    expect(find.text('eSIM'), findsOneWidget);
    expect(find.text('Top Up'), findsOneWidget);
    final flightTop = tester.getTopLeft(
      find.byKey(const Key('airport-flight-status-action')),
    );
    final esimTop = tester.getTopLeft(
      find.byKey(const Key('airport-esim-action')),
    );
    final topUpTop = tester.getTopLeft(
      find.byKey(const Key('airport-top-up-action')),
    );
    expect(flightTop.dy, esimTop.dy);
    expect(esimTop.dy, topUpTop.dy);
    await tester.dragUntilVisible(
      find.byKey(const Key('discover-haiti-banner')),
      find.byKey(const Key('airport-kiosk-home-scroll')),
      const Offset(0, -300),
    );
    expect(find.byKey(const Key('discover-haiti-banner')), findsOneWidget);
    expect(find.text('Discover Haiti'), findsOneWidget);
    await tester.dragUntilVisible(
      find.byKey(const Key('airport-utility-footer')),
      find.byKey(const Key('airport-kiosk-home-scroll')),
      const Offset(0, -300),
    );
    expect(find.text('Need help?'), findsOneWidget);
    expect(find.text('Secure & Trusted'), findsOneWidget);
    expect(find.text('Receipt / Reprint'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('airport kiosk remains scrollable on a compact display', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MaterialApp(home: AirportKioskEntryScreen()));
    await tester.pump();
    await startKiosk(tester);

    expect(find.byKey(const Key('airport-reference-header')), findsOneWidget);
    expect(find.text('Port-au-Prince'), findsOneWidget);
    final homeScroll = find.byKey(const Key('airport-kiosk-home-scroll'));
    await tester.dragUntilVisible(
      find.byKey(const Key('airport-flight-status-action')),
      homeScroll,
      const Offset(0, -200),
    );
    expect(find.text('Flight Status'), findsOneWidget);
    expect(find.text('eSIM'), findsOneWidget);
    expect(find.text('Top Up'), findsOneWidget);

    await tester.dragUntilVisible(
      find.byKey(const Key('discover-haiti-banner')),
      homeScroll,
      const Offset(0, -300),
    );
    expect(find.text('Discover Haiti'), findsOneWidget);
    await tester.dragUntilVisible(
      find.byKey(const Key('airport-utility-footer')),
      homeScroll,
      const Offset(0, -300),
    );
    expect(find.text('Need help?'), findsOneWidget);
    expect(find.text('Secure & Trusted'), findsOneWidget);
    expect(find.text('Receipt / Reprint'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('idle home returns to a fresh Sezarea screen saver', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      const MaterialApp(
        home: AirportKioskEntryScreen(
          startsInScreenSaver: false,
          idleTimeout: Duration(milliseconds: 800),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('airport-reference-header')), findsOneWidget);
    expect(find.byKey(const Key('sezarea-kiosk-screensaver')), findsNothing);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('airport-reference-header')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('sezarea-kiosk-screensaver')), findsNothing);

    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byKey(const Key('sezarea-kiosk-screensaver')), findsOneWidget);
    expect(find.text('BIENVENUE EN HAÏTI'), findsOneWidget);
    expect(find.text('TOUCHEZ POUR COMMENCER'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('screen saver advances through configured Haiti scenes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MaterialApp(home: AirportKioskEntryScreen()));
    await tester.pump();

    expect(find.text('Votre voyage commence ici'), findsOneWidget);
    final promptCenter = tester.getCenter(
      find.byKey(const Key('sezarea-kiosk-touch-to-start')),
    );
    expect(promptCenter.dx, closeTo(600, 1));
    expect(promptCenter.dy, closeTo(450, 1));
    expect(
      tester
          .getCenter(find.byKey(const Key('sezarea-kiosk-scene-information')))
          .dx,
      lessThan(promptCenter.dx),
    );
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('Citadelle Laferrière'), findsOneWidget);
    expect(
      tester
          .getCenter(find.byKey(const Key('sezarea-kiosk-scene-information')))
          .dx,
      greaterThan(promptCenter.dx),
    );
    expect(find.text('TOUCHEZ POUR COMMENCER'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('start touch cannot activate a home service underneath', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1710, 895);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MaterialApp(home: AirportKioskEntryScreen()));
    await tester.pump();
    await tester.tapAt(const Offset(855, 798));
    await tester.pump(const Duration(milliseconds: 1000));

    expect(find.byKey(const Key('sezarea-kiosk-home')), findsOneWidget);
    expect(find.byKey(const Key('airport-esim-action')), findsOneWidget);
    expect(find.text('Seza eSIM POS'), findsNothing);
  });

  testWidgets('Flight Status opens the Sezarea live flight board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    final flights = _FakeKioskFlightDataSource();

    await tester.pumpWidget(
      MaterialApp(home: AirportKioskEntryScreen(flightDataSource: flights)),
    );
    await tester.pump();
    await startKiosk(tester);
    await tester.tap(find.byKey(const Key('airport-flight-status-action')));
    await tester.pumpAndSettle();

    expect(find.text('SEZAREA KIOSK · VOLS'), findsOneWidget);
    expect(find.text('Arrivées'), findsWidgets);
    expect(find.text('Port-au-Prince · PAP'), findsOneWidget);
    expect(find.text('S6 101'), findsOneWidget);
    expect(find.text('Cap-Haïtien (CAP)'), findsOneWidget);
    expect(find.textContaining('D2'), findsOneWidget);
    expect(find.text('Atterri'), findsOneWidget);
    expect(find.byKey(const Key('sezarea-flight-mock-notice')), findsOneWidget);
    expect(find.text('Airport Sales Mode'), findsNothing);
    expect(find.text('Sell when flights move'), findsNothing);
    expect(find.textContaining('SezaPay'), findsNothing);

    await tester.tap(find.byKey(const Key('sezarea-flight-departures')));
    await tester.pumpAndSettle();
    expect(find.text('S6 102'), findsOneWidget);
    expect(find.text('Parti'), findsOneWidget);
    expect(flights.requestedModes, <String>['arrivals', 'departures']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sezarea flight board remains usable on a compact kiosk', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      MaterialApp(
        home: SezareaKioskFlightBoardScreen(
          dataSource: _FakeKioskFlightDataSource(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sezarea-flight-board-hero')), findsOneWidget);
    expect(find.byKey(const Key('sezarea-flight-airport')), findsOneWidget);
    expect(find.byKey(const Key('sezarea-flight-search')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('S6 101'),
      350,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('sezarea-flight-board-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('S6 101'), findsOneWidget);
    expect(find.text('Atterri'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('latest flight selection wins over a slower refresh', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    final flights = _DelayedKioskFlightDataSource();

    await tester.pumpWidget(
      MaterialApp(home: SezareaKioskFlightBoardScreen(dataSource: flights)),
    );
    await tester.pump();
    expect(flights.requestedModes, <String>['arrivals']);

    await tester.tap(find.byKey(const Key('sezarea-flight-departures')));
    await tester.pump();
    expect(flights.requestedModes, <String>['arrivals', 'departures']);

    flights.complete('departures');
    await tester.pumpAndSettle();
    expect(find.text('DEPARTURES 1'), findsOneWidget);

    flights.complete('arrivals');
    await tester.pump();
    expect(find.text('DEPARTURES 1'), findsOneWidget);
    expect(find.text('ARRIVALS 1'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _FakeKioskFlightDataSource implements SezareaKioskFlightDataSource {
  final List<String> requestedModes = <String>[];

  @override
  Future<SezareaKioskFlightResult> fetchFlights({
    required String airport,
    required String mode,
    required DateTime date,
    String flightNumber = '',
  }) async {
    requestedModes.add(mode);
    final arrival = mode == 'arrivals';
    return SezareaKioskFlightResult(
      airport: airport,
      mode: mode,
      provider: 'mock',
      usedMockData: true,
      cached: false,
      flights: <SezareaKioskFlight>[
        SezareaKioskFlight(
          airline: 'Sunrise Airways',
          flightNumber: arrival ? 'S6 101' : 'S6 102',
          type: arrival ? 'arrival' : 'departure',
          airport: 'PAP',
          routeAirport: 'Cap-Haïtien (CAP)',
          scheduledTime: '2026-08-30T09:00:00-04:00',
          actualTime: '2026-08-30T09:06:00-04:00',
          status: arrival ? 'Landed' : 'Departed',
          terminal: 'North',
          gate: 'D2',
        ),
      ],
    );
  }
}

class _DelayedKioskFlightDataSource implements SezareaKioskFlightDataSource {
  final List<String> requestedModes = <String>[];
  final Map<String, Completer<SezareaKioskFlightResult>> _requests =
      <String, Completer<SezareaKioskFlightResult>>{};

  @override
  Future<SezareaKioskFlightResult> fetchFlights({
    required String airport,
    required String mode,
    required DateTime date,
    String flightNumber = '',
  }) {
    requestedModes.add(mode);
    final request = Completer<SezareaKioskFlightResult>();
    _requests[mode] = request;
    return request.future;
  }

  void complete(String mode) {
    _requests[mode]!.complete(
      SezareaKioskFlightResult(
        airport: 'PAP',
        mode: mode,
        provider: 'test',
        usedMockData: false,
        cached: false,
        flights: <SezareaKioskFlight>[
          SezareaKioskFlight(
            airline: 'Test Air',
            flightNumber: '${mode.toUpperCase()} 1',
            type: mode == 'arrivals' ? 'arrival' : 'departure',
            airport: 'PAP',
            routeAirport: 'Cap-Haïtien (CAP)',
            scheduledTime: '2026-08-30T09:00:00-04:00',
            actualTime: '',
            status: 'On Time',
            terminal: 'Main',
            gate: 'A1',
          ),
        ],
      ),
    );
  }
}
