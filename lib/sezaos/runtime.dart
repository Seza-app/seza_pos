import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:seza_pos/config/seza_backend_config.dart';

import 'journal.dart';
import 'readiness.dart';

class PlatformReadinessSnapshot {
  const PlatformReadinessSnapshot({
    required this.hardwareAvailable,
    required this.permissionsGranted,
    required this.managedDeviceAuthorized,
    required this.manufacturer,
    required this.model,
    required this.installedVersion,
  });

  final bool hardwareAvailable;
  final bool permissionsGranted;
  final bool managedDeviceAuthorized;
  final String manufacturer;
  final String model;
  final String installedVersion;

  static const unavailable = PlatformReadinessSnapshot(
    hardwareAvailable: false,
    permissionsGranted: false,
    managedDeviceAuthorized: false,
    manufacturer: 'Unavailable',
    model: 'Unavailable',
    installedVersion: '0.0.0',
  );
}

class SezaOsProvisioning {
  const SezaOsProvisioning({
    required this.merchantId,
    required this.terminalId,
    required this.merchantStatus,
    required this.deviceRegistered,
    required this.deviceCertified,
    required this.complianceValidUntil,
    required this.minimumAppVersion,
    required this.trustedServerTime,
    required this.offlineGraceHours,
    required this.policyVersion,
  });

  final String merchantId;
  final String terminalId;
  final MerchantAccountStatus merchantStatus;
  final bool deviceRegistered;
  final bool deviceCertified;
  final DateTime complianceValidUntil;
  final String minimumAppVersion;
  final DateTime trustedServerTime;
  final int offlineGraceHours;
  final String policyVersion;

  factory SezaOsProvisioning.fromJson(Map<String, dynamic> json) {
    final raw = json['sezaOs'];
    final body = raw is Map
        ? Map<String, dynamic>.from(raw)
        : Map<String, dynamic>.from(json);
    final merchantId = (body['merchantId'] ?? body['resellerId'] ?? '')
        .toString()
        .trim();
    final terminalId = (body['terminalId'] ?? '').toString().trim();
    final compliance = DateTime.tryParse(
      (body['complianceValidUntil'] ?? '').toString(),
    );
    final trustedTime = DateTime.tryParse(
      (body['trustedServerTime'] ?? body['serverTime'] ?? '').toString(),
    );
    final minimumVersion = (body['minimumAppVersion'] ?? '1.0.0')
        .toString()
        .trim();
    final grace = int.tryParse((body['offlineGraceHours'] ?? 72).toString());
    if (merchantId.isEmpty ||
        terminalId.isEmpty ||
        compliance == null ||
        trustedTime == null ||
        minimumVersion.isEmpty ||
        grace == null ||
        grace < 1) {
      throw const FormatException('Invalid SezaOS provisioning payload');
    }
    final statusName = (body['merchantStatus'] ?? 'suspended')
        .toString()
        .trim()
        .toLowerCase();
    final status = MerchantAccountStatus.values.firstWhere(
      (value) => value.name == statusName,
      orElse: () => MerchantAccountStatus.suspended,
    );
    return SezaOsProvisioning(
      merchantId: merchantId,
      terminalId: terminalId,
      merchantStatus: status,
      deviceRegistered: body['deviceRegistered'] == true,
      deviceCertified: body['deviceCertified'] == true,
      complianceValidUntil: compliance.toUtc(),
      minimumAppVersion: minimumVersion,
      trustedServerTime: trustedTime.toUtc(),
      offlineGraceHours: grace,
      policyVersion: (body['policyVersion'] ?? 'unversioned').toString(),
    );
  }
}

class SezaOsPlatform {
  static const _channel = MethodChannel('com.sezapay.pos/platform');

  Future<PlatformReadinessSnapshot> inspectReadiness() async {
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'inspectReadiness',
      );
      return PlatformReadinessSnapshot(
        hardwareAvailable: result?['hardwareAvailable'] == true,
        permissionsGranted: result?['permissionsGranted'] == true,
        managedDeviceAuthorized: result?['managedDeviceAuthorized'] == true,
        manufacturer: result?['manufacturer']?.toString() ?? 'Unavailable',
        model: result?['model']?.toString() ?? 'Unavailable',
        installedVersion: result?['installedVersion']?.toString() ?? '0.0.0',
      );
    } on PlatformException {
      return PlatformReadinessSnapshot.unavailable;
    } on MissingPluginException {
      // The native readiness channel is implemented by the Android terminal
      // shell. iOS uses the same authenticated backend provisioning and
      // encrypted journal checks, but does not have that Android channel.
      // Do not mark a valid iOS terminal as unsupported purely because the
      // optional Android bridge is absent.
      if (Platform.isIOS) {
        return const PlatformReadinessSnapshot(
          hardwareAvailable: true,
          permissionsGranted: true,
          managedDeviceAuthorized: false,
          manufacturer: 'Apple',
          model: 'iOS terminal',
          installedVersion: '1.0.0',
        );
      }
      return PlatformReadinessSnapshot.unavailable;
    }
  }

  Future<void> openWifiSettings() => _invoke('openWifiSettings');
  Future<void> openAppUpdate() => _invoke('openAppUpdate');
  Future<void> contactSupport() => _invoke('contactSupport');

  Future<bool> getLaunchOnBoot() async {
    try {
      return await _channel.invokeMethod<bool>('getLaunchOnBoot') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> setLaunchOnBoot(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setLaunchOnBoot', {
        'enabled': enabled,
      });
    } on PlatformException {
      // The admin screen reads the persisted value again after the request.
    } on MissingPluginException {
      // Desktop and widget-test targets do not provide Android boot launch.
    }
  }

  Future<void> _invoke(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException {
      // Recovery actions are best effort and remain available for retry.
    } on MissingPluginException {
      // Non-Android targets intentionally have no system recovery actions.
    }
  }
}

class SezaOsRuntime extends ChangeNotifier {
  SezaOsRuntime({
    EncryptedJournal? journal,
    SezaOsPlatform? platform,
    FlutterSecureStorage? secureStorage,
    DateTime Function()? clock,
  }) : journal = journal ?? EncryptedJournal(),
       platform = platform ?? SezaOsPlatform(),
       _storage = secureStorage ?? sezaOsSecureStorage,
       _clock = clock ?? DateTime.now,
       report = ReadinessReport.checking((clock ?? DateTime.now)().toUtc());

  static final SezaOsRuntime instance = SezaOsRuntime();

  static const _adminSaltKey = 'sezaos-admin-pin-salt-v1';
  static const _adminHashKey = 'sezaos-admin-pin-hash-v1';
  static const _boundMerchantKey = 'sezaos-bound-merchant-v1';
  static const _terminalIdKey = 'sezaos-terminal-id-v1';
  static const _defaultApiBase = SezaBackendConfig.apiBase;

  final EncryptedJournal journal;
  final SezaOsPlatform platform;
  final FlutterSecureStorage _storage;
  final DateTime Function() _clock;

  ReadinessReport report;
  bool initialized = false;
  bool checking = false;
  bool launchOnBoot = false;
  bool sessionBound = false;
  bool _readinessPolicyAvailable = false;
  bool syncing = false;
  int pendingOutboxCount = 0;
  DateTime? lastSyncAt;
  String? lastSyncError;
  Future<void>? _initialization;
  Timer? _syncTimer;
  String _apiBase = _defaultApiBase;
  String _sessionToken = '';
  String _resellerId = '';
  String _terminalId = '';
  String _appVersion = '1.0.0';
  String _platformName = '';
  String _deviceInfo = '';

  /// True only when the merchant backend has supplied a readiness policy, or
  /// the same merchant has a complete policy retained from an earlier session.
  bool get readinessPolicyAvailable => _readinessPolicyAvailable;

  bool get merchantServicesBlocked => shouldBlockMerchantServices(
    authenticatedSession: sessionBound,
    policyAvailable: _readinessPolicyAvailable,
    report: report,
  );

  Future<void> initialize() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    if (initialized) return;
    checking = true;
    notifyListeners();
    try {
      await journal.initialize();
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('SezaOS encrypted journal failed to open: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
    launchOnBoot = await platform.getLaunchOnBoot();
    await retryReadiness();
    initialized = true;
    checking = false;
    notifyListeners();
  }

  Future<ReadinessReport> retryReadiness() async {
    checking = true;
    notifyListeners();
    try {
      final source = _ProvisionedFactsSource(
        journal: journal,
        platform: platform,
        storage: _storage,
        clock: _clock,
      );
      report = await ReadinessService(source: source, clock: _clock).evaluate();
    } catch (error) {
      report = ReadinessReport(
        checkedAt: _clock().toUtc(),
        checks: const [
          ReadinessCheck(
            code: ReadinessCode.journal,
            passed: false,
            reason: 'Readiness services could not complete',
          ),
        ],
      );
    }
    checking = false;
    notifyListeners();
    unawaited(
      recordDiagnostic(
        report.blocked ? 'readiness_blocked' : 'readiness_valid',
        level: report.blocked ? 'ERROR' : 'INFO',
        supportCode: report.primaryFailure?.supportCode,
        details: {
          'blocked_check_count': report.checks
              .where((check) => !check.passed)
              .length,
        },
      ),
    );
    return report;
  }

  Future<bool> requirePaymentReady() async {
    if (!sessionBound) return false;
    await initialize();
    final current = await retryReadiness();
    return !shouldBlockMerchantServices(
      authenticatedSession: sessionBound,
      policyAvailable: _readinessPolicyAvailable,
      report: current,
    );
  }

  Future<bool> bindAuthenticatedSession({
    required String resellerId,
    required String sessionToken,
    String apiBase = _defaultApiBase,
    String appVersion = '1.0.0',
    String platform = '',
    String deviceInfo = '',
  }) async {
    final rid = resellerId.trim();
    final token = sessionToken.trim();
    if (rid.isEmpty || token.isEmpty) return false;
    await initialize();

    final previouslyBound = await _safeStorageRead(_boundMerchantKey);
    if (previouslyBound != null && previouslyBound != rid) {
      await _clearProvisionedFacts();
    }
    _readinessPolicyAvailable = await _hasStoredPolicyForMerchant(rid);

    _apiBase = apiBase.replaceAll(RegExp(r'/+$'), '');
    _sessionToken = token;
    _resellerId = rid;
    _appVersion = appVersion.trim().isEmpty ? '1.0.0' : appVersion.trim();
    _platformName = platform.trim();
    _deviceInfo = deviceInfo.trim();
    _terminalId = await _loadOrCreateTerminalId();
    sessionBound = true;
    notifyListeners();

    try {
      final payload = await _postJson('/api/sezaos/bootstrap', {
        'resellerId': rid,
        'terminalId': _terminalId,
        'appVersion': _appVersion,
        'platform': _platformName,
        'deviceInfo': _deviceInfo,
      });
      final provisioning = SezaOsProvisioning.fromJson(payload);
      if (provisioning.merchantId != rid) {
        throw const FormatException('SezaOS merchant/session mismatch');
      }
      await _applyProvisioning(provisioning);
      _readinessPolicyAvailable = true;
    } catch (error) {
      lastSyncError = 'Provisioning unavailable: ${error.runtimeType}';
      await recordDiagnostic(
        'provisioning_failed',
        level: 'ERROR',
        details: {'error_type': error.runtimeType.toString()},
      );
    }

    await retryReadiness();
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(syncOutbox());
    });
    unawaited(syncOutbox());
    return !merchantServicesBlocked;
  }

  Future<void> unbindAuthenticatedSession() async {
    _syncTimer?.cancel();
    _syncTimer = null;
    _sessionToken = '';
    _resellerId = '';
    sessionBound = false;
    _readinessPolicyAvailable = false;
    syncing = false;
    notifyListeners();
  }

  Future<void> syncOutbox() async {
    if (!sessionBound || syncing || !journal.isOpen) return;
    syncing = true;
    notifyListeners();
    List<JournalOutboxRecord> pending = const [];
    try {
      pending = await journal.pendingOutbox(limit: 100);
      pendingOutboxCount = pending.length;
      if (pending.isEmpty) {
        lastSyncError = null;
        return;
      }
      final response = await _postJson('/api/sezaos/events', {
        'resellerId': _resellerId,
        'terminalId': _terminalId,
        'events': pending.map((event) => event.toWire()).toList(),
      });
      final rawAccepted = response['acceptedEntryHashes'];
      final accepted = rawAccepted is List
          ? rawAccepted.map((value) => value.toString()).toList()
          : const <String>[];
      if (accepted.isEmpty) {
        throw const FormatException('SezaOS sync acknowledged no events');
      }
      final serverTime = DateTime.tryParse(
        (response['serverTime'] ?? '').toString(),
      );
      await journal.markOutboxSynced(
        accepted,
        syncedAt: serverTime ?? _clock().toUtc(),
      );
      lastSyncAt = serverTime?.toUtc() ?? _clock().toUtc();
      lastSyncError = null;
      pendingOutboxCount = (await journal.outboxStats()).pending;
    } catch (error) {
      lastSyncError = 'Sync unavailable: ${error.runtimeType}';
      if (pending.isNotEmpty) {
        await journal.markOutboxFailed(
          pending.map((event) => event.entryHash),
          lastSyncError!,
        );
      }
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<void> recordCreated({
    required String transactionId,
    required String idempotencyKey,
    required int amountMinor,
    required String rail,
  }) async {
    await _requireReadyOrThrow();
    await journal.appendPaymentTransition(
      transactionId: transactionId,
      idempotencyKey: idempotencyKey,
      state: JournalPaymentState.created,
      amountMinor: amountMinor,
      details: {'rail': rail},
    );
    unawaited(syncOutbox());
  }

  Future<void> recordSubmitted({
    required String transactionId,
    required String idempotencyKey,
    required int amountMinor,
    required String rail,
    required String providerReference,
  }) async {
    await _requireReadyOrThrow();
    await journal.appendPaymentTransition(
      transactionId: transactionId,
      idempotencyKey: idempotencyKey,
      state: JournalPaymentState.submitted,
      amountMinor: amountMinor,
      providerReference: providerReference,
      details: {'rail': rail},
    );
    unawaited(syncOutbox());
  }

  Future<void> recordApproved({
    required String transactionId,
    required String idempotencyKey,
    required int amountMinor,
    required String rail,
    required String providerReference,
  }) async {
    await _requireReadyOrThrow();
    await journal.appendPaymentTransition(
      transactionId: transactionId,
      idempotencyKey: idempotencyKey,
      state: JournalPaymentState.approved,
      amountMinor: amountMinor,
      providerReference: providerReference,
      details: {'rail': rail},
    );
    unawaited(syncOutbox());
  }

  Future<void> recordTerminalOutcome({
    required String transactionId,
    required String idempotencyKey,
    required int amountMinor,
    required String rail,
    required String providerReference,
    required bool cancelled,
  }) async {
    await initialize();
    await journal.appendPaymentTransition(
      transactionId: transactionId,
      idempotencyKey: idempotencyKey,
      state: cancelled
          ? JournalPaymentState.cancelled
          : JournalPaymentState.failed,
      amountMinor: amountMinor,
      providerReference: providerReference,
      details: {'rail': rail},
    );
    unawaited(syncOutbox());
  }

  Future<void> _requireReadyOrThrow() async {
    if (!await requirePaymentReady()) {
      throw ReadinessBlockedException(report);
    }
  }

  Future<void> recordDiagnostic(
    String event, {
    String level = 'INFO',
    String? supportCode,
    Map<String, Object?> details = const {},
  }) async {
    try {
      await journal.appendDiagnostic(
        event,
        level: level,
        supportCode: supportCode,
        details: details,
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint('SezaOS diagnostic local write failed: $error');
      }
    }
    unawaited(
      _sendRemoteDiagnostic(
        event,
        level: level,
        supportCode: supportCode,
        details: details,
      ),
    );
  }

  Future<void> _sendRemoteDiagnostic(
    String event, {
    required String level,
    String? supportCode,
    required Map<String, Object?> details,
  }) async {
    const rawEndpoint = String.fromEnvironment('SEZAPAY_DIAGNOSTICS_URL');
    final endpoint = Uri.tryParse(rawEndpoint);
    if (endpoint == null || endpoint.scheme != 'https') return;
    final client = HttpClient();
    try {
      final request = await client
          .postUrl(endpoint)
          .timeout(const Duration(seconds: 5));
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'event': event,
          'level': level,
          'occurred_at': _clock().toUtc().toIso8601String(),
          'support_code': supportCode,
          'details': details,
        }),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      await response.drain<void>();
    } catch (_) {
      // Remote diagnostics never block local readiness or payment recovery.
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> managedDeviceAuthorized() async {
    final snapshot = await platform.inspectReadiness();
    return snapshot.managedDeviceAuthorized;
  }

  Future<bool> hasAdminPin() async {
    try {
      return await _storage.read(key: _adminHashKey) != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> provisionAdminPinIfMissing(String pin) async {
    if (await hasAdminPin()) return;
    if (!RegExp(r'^\d{4,12}$').hasMatch(pin)) return;
    await setAdminPin(pin);
  }

  Future<void> setAdminPin(String pin) async {
    if (!RegExp(r'^\d{4,12}$').hasMatch(pin)) {
      throw const FormatException('PIN must contain 4-12 digits');
    }
    final random = Random.secure();
    final salt = base64UrlEncode(
      List<int>.generate(24, (_) => random.nextInt(256)),
    );
    await _storage.write(key: _adminSaltKey, value: salt);
    await _storage.write(key: _adminHashKey, value: _adminHash(pin, salt));
  }

  Future<bool> verifyAdminPin(String pin) async {
    final salt = await _storage.read(key: _adminSaltKey);
    final expected = await _storage.read(key: _adminHashKey);
    if (salt == null || expected == null) return false;
    final actual = _adminHash(pin, salt);
    if (actual.length != expected.length) return false;
    var difference = 0;
    for (var index = 0; index < actual.length; index++) {
      difference |= actual.codeUnitAt(index) ^ expected.codeUnitAt(index);
    }
    return difference == 0;
  }

  static String _adminHash(String pin, String salt) {
    var digest = sha256.convert(utf8.encode('$salt:$pin')).bytes;
    for (var round = 0; round < 120000; round++) {
      digest = sha256.convert([...digest, ...utf8.encode(salt)]).bytes;
    }
    return base64UrlEncode(digest);
  }

  Future<void> setLaunchOnBoot(bool enabled) async {
    await platform.setLaunchOnBoot(enabled);
    launchOnBoot = await platform.getLaunchOnBoot();
    notifyListeners();
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, Object?> body,
  ) async {
    final uri = Uri.parse('$_apiBase$path');
    if (uri.scheme != 'https' && uri.host != '127.0.0.1') {
      throw const FormatException('SezaOS API requires HTTPS');
    }
    final client = HttpClient();
    try {
      final request = await client
          .postUrl(uri)
          .timeout(const Duration(seconds: 12));
      request.headers.contentType = ContentType.json;
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer $_sessionToken',
      );
      request.headers.set('x-session-token', _sessionToken);
      request.headers.set('x-reseller-id', _resellerId);
      request.write(jsonEncode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final text = await response.transform(utf8.decoder).join();
      Map<String, dynamic> decoded = const {};
      try {
        final value = jsonDecode(text);
        if (value is Map) decoded = Map<String, dynamic>.from(value);
      } catch (_) {
        decoded = const {};
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          (decoded['error'] ?? 'HTTP ${response.statusCode}').toString(),
          uri: uri,
        );
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _applyProvisioning(SezaOsProvisioning provisioning) async {
    await Future.wait([
      _storage.write(
        key: 'sezaos-compliance-valid-until',
        value: provisioning.complianceValidUntil.toIso8601String(),
      ),
      _storage.write(
        key: 'sezaos-trusted-time-verified-at',
        value: provisioning.trustedServerTime.toIso8601String(),
      ),
      _storage.write(
        key: 'sezaos-offline-grace-hours',
        value: provisioning.offlineGraceHours.toString(),
      ),
      _storage.write(
        key: 'sezaos-merchant-account-status',
        value: provisioning.merchantStatus.name,
      ),
      _storage.write(
        key: 'sezaos-device-registered',
        value: provisioning.deviceRegistered.toString(),
      ),
      _storage.write(
        key: 'sezaos-device-certified',
        value: provisioning.deviceCertified.toString(),
      ),
      _storage.write(
        key: 'sezaos-minimum-app-version',
        value: provisioning.minimumAppVersion,
      ),
      _storage.write(key: _boundMerchantKey, value: provisioning.merchantId),
      _storage.write(key: _terminalIdKey, value: provisioning.terminalId),
      _storage.write(
        key: 'sezaos-policy-version',
        value: provisioning.policyVersion,
      ),
    ]);
  }

  Future<String> _loadOrCreateTerminalId() async {
    final existing = await _safeStorageRead(_terminalIdKey);
    if (existing != null && existing.trim().isNotEmpty) return existing.trim();
    final random = Random.secure();
    final bytes = List<int>.generate(18, (_) => random.nextInt(256));
    final generated = 'szterm_${base64UrlEncode(bytes).replaceAll('=', '')}';
    await _storage.write(key: _terminalIdKey, value: generated);
    return generated;
  }

  Future<String?> _safeStorageRead(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearProvisionedFacts() async {
    _readinessPolicyAvailable = false;
    for (final key in const [
      'sezaos-compliance-valid-until',
      'sezaos-trusted-time-verified-at',
      'sezaos-offline-grace-hours',
      'sezaos-merchant-account-status',
      'sezaos-device-registered',
      'sezaos-device-certified',
      'sezaos-minimum-app-version',
      'sezaos-policy-version',
      _boundMerchantKey,
    ]) {
      await _storage.delete(key: key);
    }
  }

  Future<bool> _hasStoredPolicyForMerchant(String merchantId) async {
    final values = await Future.wait([
      _safeStorageRead(_boundMerchantKey),
      _safeStorageRead('sezaos-compliance-valid-until'),
      _safeStorageRead('sezaos-trusted-time-verified-at'),
      _safeStorageRead('sezaos-merchant-account-status'),
      _safeStorageRead('sezaos-device-registered'),
      _safeStorageRead('sezaos-device-certified'),
      _safeStorageRead('sezaos-minimum-app-version'),
      _safeStorageRead('sezaos-policy-version'),
    ]);
    return values.first == merchantId && values.every((value) => value != null);
  }
}

class ReadinessBlockedException implements Exception {
  const ReadinessBlockedException(this.report);

  final ReadinessReport report;
}

class _ProvisionedFactsSource implements ReadinessFactsSource {
  _ProvisionedFactsSource({
    required this.journal,
    required this.platform,
    required this.storage,
    required this.clock,
  });

  final EncryptedJournal journal;
  final SezaOsPlatform platform;
  final FlutterSecureStorage storage;
  final DateTime Function() clock;

  @override
  Future<ReadinessFacts> load() async {
    final now = clock().toUtc();
    final device = await platform.inspectReadiness();
    final compliance = DateTime.tryParse(
      await _read('sezaos-compliance-valid-until') ?? '',
    );
    final trustedTime = DateTime.tryParse(
      await _read('sezaos-trusted-time-verified-at') ?? '',
    );
    final graceHours = int.tryParse(
      await _read('sezaos-offline-grace-hours') ?? '',
    );
    final merchantStatus = await _read('sezaos-merchant-account-status');
    final registered = await _read('sezaos-device-registered');
    final certified = await _read('sezaos-device-certified');
    final minimumVersion = await _read('sezaos-minimum-app-version');

    return ReadinessFacts(
      journalAvailable: journal.isOpen,
      encryptionKeyAvailable: await journal.encryptionKeyAvailable(),
      complianceValidUntil:
          compliance ?? (kDebugMode ? _endOfMonth(now) : DateTime.utc(1970)),
      merchantAccountStatus: MerchantAccountStatus.values.firstWhere(
        (status) =>
            status.name ==
            (merchantStatus ?? (kDebugMode ? 'active' : 'suspended')),
        orElse: () => MerchantAccountStatus.suspended,
      ),
      deviceRegistered:
          registered == 'true' || (registered == null && kDebugMode),
      deviceCertified: certified == 'true' || (certified == null && kDebugMode),
      installedVersion: device.installedVersion,
      minimumVersion:
          minimumVersion ?? (kDebugMode ? device.installedVersion : '9999.0.0'),
      trustedTimeLastVerifiedAt:
          trustedTime ?? (kDebugMode ? now : DateTime.utc(1970)),
      offlineGracePeriod: Duration(hours: graceHours ?? 72),
      requiredHardwareAvailable: device.hardwareAvailable,
      requiredPermissionsGranted: device.permissionsGranted,
    );
  }

  Future<String?> _read(String key) async {
    try {
      return await storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  static DateTime _endOfMonth(DateTime now) => DateTime.utc(
    now.year,
    now.month + 1,
  ).subtract(const Duration(microseconds: 1));
}
