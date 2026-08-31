import 'package:flutter_test/flutter_test.dart';
import 'package:seza_pos/sezaos/readiness.dart';
import 'package:seza_pos/sezaos/runtime.dart';

void main() {
  group('SezaOsProvisioning', () {
    test('parses the authenticated backend envelope', () {
      final provisioning = SezaOsProvisioning.fromJson({
        'ok': true,
        'sezaOs': {
          'merchantId': 'seza-0000',
          'terminalId': 'szterm_abcdefghijklmnop',
          'merchantStatus': 'active',
          'deviceRegistered': true,
          'deviceCertified': true,
          'complianceValidUntil': '2026-08-25T12:00:00.000Z',
          'minimumAppVersion': '1.0.0',
          'trustedServerTime': '2026-07-26T12:00:00.000Z',
          'offlineGraceHours': 72,
          'policyVersion': 'authenticated-terminal-v1',
        },
      });

      expect(provisioning.merchantId, 'seza-0000');
      expect(provisioning.terminalId, 'szterm_abcdefghijklmnop');
      expect(provisioning.merchantStatus, MerchantAccountStatus.active);
      expect(provisioning.deviceRegistered, isTrue);
      expect(provisioning.deviceCertified, isTrue);
      expect(provisioning.offlineGraceHours, 72);
      expect(provisioning.policyVersion, 'authenticated-terminal-v1');
      expect(provisioning.trustedServerTime.isUtc, isTrue);
    });

    test('fails closed when required policy facts are missing', () {
      expect(
        () => SezaOsProvisioning.fromJson({
          'sezaOs': {
            'merchantId': 'seza-0000',
            'terminalId': 'szterm_abcdefghijklmnop',
          },
        }),
        throwsFormatException,
      );
    });

    test('maps unknown merchant status to suspended', () {
      final provisioning = SezaOsProvisioning.fromJson({
        'merchantId': 'seza-0000',
        'terminalId': 'szterm_abcdefghijklmnop',
        'merchantStatus': 'unexpected',
        'deviceRegistered': true,
        'deviceCertified': true,
        'complianceValidUntil': '2026-08-25T12:00:00.000Z',
        'minimumAppVersion': '1.0.0',
        'trustedServerTime': '2026-07-26T12:00:00.000Z',
        'offlineGraceHours': 72,
      });

      expect(provisioning.merchantStatus, MerchantAccountStatus.suspended);
    });
  });
}
