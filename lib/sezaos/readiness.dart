enum MerchantAccountStatus { active, suspended, closed }

enum ReadinessCode {
  journal('Encrypted local journal', 'SZ-JOURNAL-001'),
  encryptionKey('Encryption key', 'SZ-KEY-001'),
  compliance('Monthly compliance', 'SZ-COMPLIANCE-001'),
  merchantAccount('Merchant account', 'SZ-MERCHANT-001'),
  deviceRegistration('Device registration', 'SZ-DEVICE-001'),
  deviceCertification('Device certification', 'SZ-CERT-001'),
  minimumVersion('Minimum app version', 'SZ-UPDATE-001'),
  trustedTime('Trusted time', 'SZ-TIME-001'),
  hardware('Required hardware', 'SZ-HARDWARE-001'),
  permissions('Required permissions', 'SZ-PERMISSION-001');

  const ReadinessCode(this.label, this.supportCode);

  final String label;
  final String supportCode;
}

class ReadinessCheck {
  const ReadinessCheck({
    required this.code,
    required this.passed,
    required this.reason,
  });

  final ReadinessCode code;
  final bool passed;
  final String reason;

  String get supportCode => code.supportCode;
}

class ReadinessReport {
  const ReadinessReport({required this.checkedAt, required this.checks});

  final DateTime checkedAt;
  final List<ReadinessCheck> checks;

  bool get blocked => checks.any((check) => !check.passed);

  ReadinessCheck? get primaryFailure {
    for (final check in checks) {
      if (!check.passed) return check;
    }
    return null;
  }

  static ReadinessReport checking(DateTime now) =>
      ReadinessReport(checkedAt: now, checks: const []);
}

/// A readiness policy is enforced only after the merchant backend has supplied
/// one (or a previously supplied policy is stored locally). This keeps the
/// established POS flow available while an optional policy endpoint is being
/// rolled out, without weakening an explicit compliance decision.
bool shouldBlockMerchantServices({
  required bool authenticatedSession,
  required bool policyAvailable,
  required ReadinessReport report,
}) => authenticatedSession && policyAvailable && report.blocked;

class ReadinessFacts {
  const ReadinessFacts({
    required this.journalAvailable,
    required this.encryptionKeyAvailable,
    required this.complianceValidUntil,
    required this.merchantAccountStatus,
    required this.deviceRegistered,
    required this.deviceCertified,
    required this.installedVersion,
    required this.minimumVersion,
    required this.trustedTimeLastVerifiedAt,
    required this.offlineGracePeriod,
    required this.requiredHardwareAvailable,
    required this.requiredPermissionsGranted,
  });

  final bool journalAvailable;
  final bool encryptionKeyAvailable;
  final DateTime complianceValidUntil;
  final MerchantAccountStatus merchantAccountStatus;
  final bool deviceRegistered;
  final bool deviceCertified;
  final String installedVersion;
  final String minimumVersion;
  final DateTime trustedTimeLastVerifiedAt;
  final Duration offlineGracePeriod;
  final bool requiredHardwareAvailable;
  final bool requiredPermissionsGranted;
}

abstract class ReadinessFactsSource {
  Future<ReadinessFacts> load();
}

class ReadinessService {
  ReadinessService({
    required ReadinessFactsSource source,
    DateTime Function()? clock,
  }) : _source = source,
       _clock = clock ?? DateTime.now;

  final ReadinessFactsSource _source;
  final DateTime Function() _clock;

  Future<ReadinessReport> evaluate() async {
    final facts = await _source.load();
    final now = _clock().toUtc();
    final trustedAge = now.difference(facts.trustedTimeLastVerifiedAt.toUtc());
    final trustedTimeValid =
        trustedAge >= const Duration(minutes: -5) &&
        trustedAge <= facts.offlineGracePeriod;
    final versionSupported =
        compareVersions(facts.installedVersion, facts.minimumVersion) >= 0;

    return ReadinessReport(
      checkedAt: now,
      checks: List.unmodifiable([
        ReadinessCheck(
          code: ReadinessCode.journal,
          passed: facts.journalAvailable,
          reason: facts.journalAvailable
              ? 'Encrypted journal is open'
              : 'The encrypted local journal could not be opened',
        ),
        ReadinessCheck(
          code: ReadinessCode.encryptionKey,
          passed: facts.encryptionKeyAvailable,
          reason: facts.encryptionKeyAvailable
              ? 'Journal encryption key is available'
              : 'The journal encryption key is unavailable',
        ),
        ReadinessCheck(
          code: ReadinessCode.compliance,
          passed: !now.isAfter(facts.complianceValidUntil.toUtc()),
          reason: !now.isAfter(facts.complianceValidUntil.toUtc())
              ? 'Compliance valid through ${_date(facts.complianceValidUntil)}'
              : 'Monthly compliance expired on '
                    '${_date(facts.complianceValidUntil)}',
        ),
        ReadinessCheck(
          code: ReadinessCode.merchantAccount,
          passed: facts.merchantAccountStatus == MerchantAccountStatus.active,
          reason: facts.merchantAccountStatus == MerchantAccountStatus.active
              ? 'Merchant account is active'
              : 'Merchant account is ${facts.merchantAccountStatus.name}',
        ),
        ReadinessCheck(
          code: ReadinessCode.deviceRegistration,
          passed: facts.deviceRegistered,
          reason: facts.deviceRegistered
              ? 'Device is registered'
              : 'Device registration is missing',
        ),
        ReadinessCheck(
          code: ReadinessCode.deviceCertification,
          passed: facts.deviceCertified,
          reason: facts.deviceCertified
              ? 'Device certificate is valid'
              : 'Device certification is missing or expired',
        ),
        ReadinessCheck(
          code: ReadinessCode.minimumVersion,
          passed: versionSupported,
          reason: versionSupported
              ? 'App version ${facts.installedVersion} is supported'
              : 'Update required: ${facts.minimumVersion} or newer',
        ),
        ReadinessCheck(
          code: ReadinessCode.trustedTime,
          passed: trustedTimeValid,
          reason: trustedTimeValid
              ? 'Trusted time is within the offline grace period'
              : 'Trusted time expired; reconnect to verify device time',
        ),
        ReadinessCheck(
          code: ReadinessCode.hardware,
          passed: facts.requiredHardwareAvailable,
          reason: facts.requiredHardwareAvailable
              ? 'Required device hardware is available'
              : 'Required device hardware check failed',
        ),
        ReadinessCheck(
          code: ReadinessCode.permissions,
          passed: facts.requiredPermissionsGranted,
          reason: facts.requiredPermissionsGranted
              ? 'Required app permissions are granted'
              : 'A required app permission is missing',
        ),
      ]),
    );
  }

  static int compareVersions(String left, String right) {
    final leftParts = _versionParts(left);
    final rightParts = _versionParts(right);
    final length = leftParts.length > rightParts.length
        ? leftParts.length
        : rightParts.length;
    for (var index = 0; index < length; index++) {
      final leftValue = index < leftParts.length ? leftParts[index] : 0;
      final rightValue = index < rightParts.length ? rightParts[index] : 0;
      if (leftValue != rightValue) return leftValue.compareTo(rightValue);
    }
    return 0;
  }

  static List<int> _versionParts(String value) {
    final core = value.split('+').first.split('-').first;
    return core
        .split('.')
        .map((part) => int.tryParse(part) ?? 0)
        .toList(growable: false);
  }

  static String _date(DateTime value) {
    final utc = value.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';
  }
}

class StaticReadinessFactsSource implements ReadinessFactsSource {
  StaticReadinessFactsSource(this.facts);

  ReadinessFacts facts;

  @override
  Future<ReadinessFacts> load() async => facts;
}
