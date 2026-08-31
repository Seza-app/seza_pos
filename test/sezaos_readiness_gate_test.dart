import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/sezaos/readiness.dart';

void main() {
  final blockedReport = ReadinessReport(
    checkedAt: DateTime.utc(2026, 8, 30),
    checks: const [
      ReadinessCheck(
        code: ReadinessCode.compliance,
        passed: false,
        reason: 'Monthly compliance expired',
      ),
    ],
  );

  test('unavailable supplemental policy does not block the existing POS', () {
    expect(
      shouldBlockMerchantServices(
        authenticatedSession: true,
        policyAvailable: false,
        report: blockedReport,
      ),
      isFalse,
    );
  });

  test('an explicit merchant policy continues to enforce failed readiness', () {
    expect(
      shouldBlockMerchantServices(
        authenticatedSession: true,
        policyAvailable: true,
        report: blockedReport,
      ),
      isTrue,
    );
  });
}
