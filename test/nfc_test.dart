import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:seza_pos/screens/app_modules.dart';
import 'package:seza_pos/seza_ai/ai_language.dart';

const _nfcChannel = MethodChannel('plugins.flutter.io/nfc_manager');

// Silence unrelated plugin channels that the widget imports but doesn't call.
const _silencedChannels = [
  'flutter.io/speech_to_text',
  'stripe_terminal',
  'com.google.android.gms/tasks',
];

void _setNfcHandler(Future<Object?> Function(MethodCall) handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_nfcChannel, handler);
}

void _clearNfcHandler() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_nfcChannel, null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final ch in _silencedChannels) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannel(ch), (_) async => null);
  }

  // ──────────────────────────────────────────────────────────
  // Unit tests: NfcManager platform-channel contract
  // ──────────────────────────────────────────────────────────

  group('NfcManager.isAvailable — channel contract', () {
    tearDown(_clearNfcHandler);

    test('returns true when platform reports NFC available', () async {
      _setNfcHandler(
        (call) async => call.method == 'Nfc#isAvailable' ? true : null,
      );
      expect(await NfcManager.instance.isAvailable(), isTrue);
    });

    test('returns false when platform reports NFC unavailable', () async {
      _setNfcHandler(
        (call) async => call.method == 'Nfc#isAvailable' ? false : null,
      );
      expect(await NfcManager.instance.isAvailable(), isFalse);
    });

    test('throws PlatformException on channel error', () async {
      _setNfcHandler((_) async {
        throw PlatformException(code: 'NFC_UNAVAILABLE');
      });
      expect(
        () => NfcManager.instance.isAvailable(),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  group('NfcManager session methods — channel contract', () {
    final log = <MethodCall>[];

    setUp(() {
      _setNfcHandler((call) async {
        log.add(call);
        return null;
      });
    });

    tearDown(() {
      log.clear();
      _clearNfcHandler();
    });

    test('startSession sends Nfc#startSession to the channel', () async {
      await NfcManager.instance.startSession(onDiscovered: (_) async {});
      expect(log.map((c) => c.method), contains('Nfc#startSession'));
    });

    test('stopSession sends Nfc#stopSession to the channel', () async {
      await NfcManager.instance.stopSession();
      expect(log.map((c) => c.method), contains('Nfc#stopSession'));
    });

    test('stopSession with errorMessage passes it to the channel', () async {
      await NfcManager.instance.stopSession(errorMessage: 'read failed');
      final call = log.firstWhere((c) => c.method == 'Nfc#stopSession');
      expect((call.arguments as Map)['errorMessage'], 'read failed');
    });
  });

  // ──────────────────────────────────────────────────────────
  // Widget tests: NFC card UI inside SezaServiceAssistantScreen
  // ──────────────────────────────────────────────────────────

  // ElevatedButton.icon / OutlinedButton.icon factory constructors create
  // private subclasses (_ElevatedButtonWithIcon etc.), not the public type.
  // Reach them via the shared ButtonStyleButton base class.
  Finder buttonContaining(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );

  // Render on a 1400 px tall surface so the NFC card sits inside the visible
  // portion of the ListView without needing any scrolling.
  Future<void> buildAndSettle(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 1400)),
        child: MaterialApp(
          home: SezaServiceAssistantScreen(
            resellerId: 'test-reseller',
            serviceKey: 'services',
            title: 'Test Assistant',
            subtitle: 'Test subtitle',
            accentColor: Colors.blue,
            initialLanguage: SezaAiLanguage.en,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapCheckNfc(WidgetTester tester) async {
    await tester.tap(buttonContaining('Check NFC'));
    await tester.pump(const Duration(milliseconds: 500));
  }

  group('NFC card — initial state', () {
    testWidgets('shows initial status and Check NFC button', (tester) async {
      _setNfcHandler((_) async => null);
      await buildAndSettle(tester);

      expect(find.text('NFC Test'), findsOneWidget);
      expect(find.text('Tap "Check NFC" to begin.'), findsOneWidget);
      expect(find.text('Check NFC'), findsOneWidget);
      expect(find.text('Scan Tag'), findsOneWidget);

      _clearNfcHandler();
    });

    testWidgets('Scan Tag button is disabled before availability check',
        (tester) async {
      _setNfcHandler((_) async => null);
      await buildAndSettle(tester);

      final scanBtn = tester.widget<ButtonStyleButton>(
        buttonContaining('Scan Tag').first,
      );
      expect(scanBtn.onPressed, isNull);

      _clearNfcHandler();
    });
  });

  group('NFC card — Check NFC tapped', () {
    tearDown(_clearNfcHandler);

    testWidgets('shows available status when NFC is present', (tester) async {
      _setNfcHandler(
        (call) async => call.method == 'Nfc#isAvailable' ? true : null,
      );
      await buildAndSettle(tester);
      await tapCheckNfc(tester);

      expect(find.text('NFC is available. Tap "Scan Tag".'), findsOneWidget);
    });

    testWidgets('shows unavailable status when NFC is absent', (tester) async {
      _setNfcHandler(
        (call) async => call.method == 'Nfc#isAvailable' ? false : null,
      );
      await buildAndSettle(tester);
      await tapCheckNfc(tester);

      expect(
        find.text('NFC is not available on this device.'),
        findsOneWidget,
      );
    });

    testWidgets('shows error status when platform throws', (tester) async {
      _setNfcHandler((_) async {
        throw PlatformException(code: 'NFC_ERROR', message: 'hardware error');
      });
      await buildAndSettle(tester);
      await tapCheckNfc(tester);

      expect(find.text('Failed to check NFC availability.'), findsOneWidget);
    });

    testWidgets('Scan Tag button becomes enabled after NFC confirmed available',
        (tester) async {
      _setNfcHandler(
        (call) async => call.method == 'Nfc#isAvailable' ? true : null,
      );
      await buildAndSettle(tester);
      await tapCheckNfc(tester);

      _setNfcHandler((_) async => null);

      final scanBtn = tester.widget<ButtonStyleButton>(
        buttonContaining('Scan Tag').first,
      );
      expect(scanBtn.onPressed, isNotNull);
    });
  });

  group('NFC card — Scan Tag tapped', () {
    tearDown(_clearNfcHandler);

    testWidgets('shows scanning status while session is active',
        (tester) async {
      _setNfcHandler((call) async {
        if (call.method == 'Nfc#isAvailable') return true;
        if (call.method == 'Nfc#startSession') return null;
        return null;
      });

      await buildAndSettle(tester);
      await tapCheckNfc(tester);

      await tester.tap(buttonContaining('Scan Tag').first);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Hold a tag near the phone...'), findsOneWidget);
    });
  });
}
