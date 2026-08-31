import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/sezaos/readiness.dart';

void main() {
  final now = DateTime.utc(2026, 7, 25, 12);

  test('valid readiness passes all critical checks', () async {
    final report = await _evaluate(_facts(now: now), now);

    expect(report.blocked, isFalse);
    expect(report.checks, hasLength(ReadinessCode.values.length));
    expect(report.checks.every((check) => check.passed), isTrue);
  });

  test('expired compliance blocks merchant readiness', () async {
    final report = await _evaluate(
      _facts(
        now: now,
        complianceValidUntil: now.subtract(const Duration(seconds: 1)),
      ),
      now,
    );

    expect(_failures(report), contains(ReadinessCode.compliance));
  });

  test('journal failure and unavailable key block readiness', () async {
    final report = await _evaluate(
      _facts(now: now, journalAvailable: false, encryptionKeyAvailable: false),
      now,
    );

    expect(
      _failures(report),
      containsAll([ReadinessCode.journal, ReadinessCode.encryptionKey]),
    );
  });

  test(
    'device registration and certification failures block readiness',
    () async {
      final report = await _evaluate(
        _facts(now: now, deviceRegistered: false, deviceCertified: false),
        now,
      );

      expect(
        _failures(report),
        containsAll([
          ReadinessCode.deviceRegistration,
          ReadinessCode.deviceCertification,
        ]),
      );
    },
  );

  test('offline grace expiry blocks trusted time', () async {
    final report = await _evaluate(
      _facts(
        now: now,
        trustedTimeLastVerifiedAt: now.subtract(const Duration(hours: 73)),
      ),
      now,
    );

    expect(_failures(report), contains(ReadinessCode.trustedTime));
  });

  test('minimum app version blocks an outdated build', () async {
    final report = await _evaluate(
      _facts(now: now, installedVersion: '1.0.0', minimumVersion: '1.1.0'),
      now,
    );

    expect(_failures(report), contains(ReadinessCode.minimumVersion));
    expect(report.primaryFailure?.supportCode, 'SZ-UPDATE-001');
  });
}

Future<ReadinessReport> _evaluate(ReadinessFacts facts, DateTime now) {
  return ReadinessService(
    source: StaticReadinessFactsSource(facts),
    clock: () => now,
  ).evaluate();
}

Set<ReadinessCode> _failures(ReadinessReport report) => report.checks
    .where((check) => !check.passed)
    .map((check) => check.code)
    .toSet();

ReadinessFacts _facts({
  required DateTime now,
  bool journalAvailable = true,
  bool encryptionKeyAvailable = true,
  DateTime? complianceValidUntil,
  MerchantAccountStatus merchantAccountStatus = MerchantAccountStatus.active,
  bool deviceRegistered = true,
  bool deviceCertified = true,
  String installedVersion = '1.0.0',
  String minimumVersion = '1.0.0',
  DateTime? trustedTimeLastVerifiedAt,
  Duration offlineGracePeriod = const Duration(hours: 72),
  bool requiredHardwareAvailable = true,
  bool requiredPermissionsGranted = true,
}) {
  return ReadinessFacts(
    journalAvailable: journalAvailable,
    encryptionKeyAvailable: encryptionKeyAvailable,
    complianceValidUntil:
        complianceValidUntil ?? now.add(const Duration(days: 7)),
    merchantAccountStatus: merchantAccountStatus,
    deviceRegistered: deviceRegistered,
    deviceCertified: deviceCertified,
    installedVersion: installedVersion,
    minimumVersion: minimumVersion,
    trustedTimeLastVerifiedAt: trustedTimeLastVerifiedAt ?? now,
    offlineGracePeriod: offlineGracePeriod,
    requiredHardwareAvailable: requiredHardwareAvailable,
    requiredPermissionsGranted: requiredPermissionsGranted,
  );
}
