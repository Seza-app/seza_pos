part of 'app_modules.dart';

class ResellerTrackingService {
  ResellerTrackingService._();

  static const String _apiBase = SezaBackendConfig.apiBase;
  static const Duration _heartbeatEvery = Duration(seconds: 45);
  static const String _consentVersion = 'gps-v1-2026-02-28';
  static const String _prefsNoticeKey = 'tracking_notice_seen_v1';
  static const String _prefsGpsKey = 'tracking_gps_enabled_v1';

  static Timer? _timer;
  static bool _running = false;
  static bool _sending = false;
  static bool _gpsEnabled = false;
  static String _resellerId = '';
  static String _sessionToken = '';
  static String _deviceInfo = '';
  static String _platform = '';
  static String _appVersion = '1.0.0';

  static Future<bool> ensureLocationConsent(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (!context.mounted) return false;
    final hasSeenNotice = prefs.getBool(_prefsNoticeKey) ?? false;
    var wantsGps = prefs.getBool(_prefsGpsKey) ?? false;

    if (!hasSeenNotice) {
      final consent = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Suivi de connexion'),
          content: const Text(
            'Pour la securite antifraude, SezaPay peut enregistrer votre '
            'IP, appareil et derniere activite. Vous pouvez aussi autoriser '
            'la position GPS en direct pendant la session.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Sans GPS'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Autoriser GPS'),
            ),
          ],
        ),
      );
      wantsGps = consent == true;
      await prefs.setBool(_prefsNoticeKey, true);
      await prefs.setBool(_prefsGpsKey, wantsGps);
    }

    if (!wantsGps) return false;
    final granted = await _ensureLocationPermission();
    if (!granted) {
      await prefs.setBool(_prefsGpsKey, false);
      return false;
    }
    return true;
  }

  static Future<void> start({
    required String resellerId,
    required String sessionToken,
    bool enableGps = false,
    String? deviceInfo,
    String? appVersion,
    String? platform,
  }) async {
    await stop(sendLogout: false);

    final rid = resellerId.trim();
    final token = sessionToken.trim();
    if (rid.isEmpty || token.isEmpty) return;

    _resellerId = rid;
    _sessionToken = token;
    _gpsEnabled = enableGps;
    _deviceInfo = (deviceInfo ?? '').trim().isNotEmpty
        ? (deviceInfo ?? '').trim()
        : _buildDeviceInfo();
    _appVersion = (appVersion ?? '').trim().isNotEmpty
        ? (appVersion ?? '').trim()
        : _appVersion;
    _platform = (platform ?? '').trim().isNotEmpty
        ? (platform ?? '').trim()
        : _detectPlatform();
    _running = true;

    await _sendHeartbeat(includeLocation: true);
    _timer = Timer.periodic(_heartbeatEvery, (_) {
      unawaited(_sendHeartbeat(includeLocation: true));
    });
  }

  static Future<void> stop({
    bool sendLogout = true,
    String? token,
    String? sessionToken,
    String? resellerId,
  }) async {
    _timer?.cancel();
    _timer = null;

    final activeToken = (sessionToken ?? token ?? _sessionToken).trim();
    final activeReseller = (resellerId ?? _resellerId).trim();
    final activeDevice = _deviceInfo;
    final activePlatform = _platform;
    final activeAppVersion = _appVersion;

    _running = false;
    _sending = false;
    _resellerId = '';
    _sessionToken = '';

    if (!sendLogout || activeToken.isEmpty) return;

    try {
      await http
          .post(
            Uri.parse('$_apiBase/api/reseller/tracking/logout'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $activeToken',
              'x-session-token': activeToken,
              if (activeReseller.isNotEmpty) 'x-reseller-id': activeReseller,
            },
            body: jsonEncode(<String, dynamic>{
              'resellerId': activeReseller,
              'sessionToken': activeToken,
              'deviceInfo': activeDevice,
              'platform': activePlatform,
              'appVersion': activeAppVersion,
            }),
          )
          .timeout(const Duration(seconds: 12));
    } catch (_) {}
  }

  static String trackingPlatform() => _detectPlatform();

  static String trackingDeviceInfo() => _buildDeviceInfo();

  static Future<void> _sendHeartbeat({required bool includeLocation}) async {
    if (!_running || _sending) return;
    if (_resellerId.isEmpty || _sessionToken.isEmpty) return;

    _sending = true;
    try {
      final payload = <String, dynamic>{
        'resellerId': _resellerId,
        'deviceInfo': _deviceInfo,
        'platform': _platform,
        'appVersion': _appVersion,
        'appState': 'foreground',
        'consentVersion': _gpsEnabled ? _consentVersion : 'no-gps',
      };

      if (_gpsEnabled && includeLocation) {
        final fix = await _getLocationFix();
        if (fix != null) {
          payload['lat'] = fix.lat;
          payload['lng'] = fix.lng;
          payload['accuracyM'] = fix.accuracyM;
          payload['speedMps'] = fix.speedMps;
          payload['headingDeg'] = fix.headingDeg;
          payload['altitudeM'] = fix.altitudeM;
        }
      }

      final resp = await http
          .post(
            Uri.parse('$_apiBase/api/reseller/tracking/heartbeat'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_sessionToken',
              'x-session-token': _sessionToken,
              'x-reseller-id': _resellerId,
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        _timer?.cancel();
        _timer = null;
        _running = false;
      }
    } catch (_) {
      // Keep tracker resilient to temporary network/location failures.
    } finally {
      _sending = false;
    }
  }

  static Future<_TrackingLocationFix?> _getLocationFix() async {
    try {
      final hasService = await Geolocator.isLocationServiceEnabled();
      if (!hasService) return null;

      final permission = await Geolocator.checkPermission();
      final canUseGps =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
      if (!canUseGps) return null;

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return null;

      return _TrackingLocationFix(
        lat: pos.latitude,
        lng: pos.longitude,
        accuracyM: pos.accuracy,
        speedMps: pos.speed,
        headingDeg: pos.heading,
        altitudeM: pos.altitude,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _ensureLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  static String _buildDeviceInfo() {
    final platform = _detectPlatform();
    final target = _enumName(defaultTargetPlatform);
    return 'flutter-$platform-$target';
  }

  static String _detectPlatform() {
    if (kIsWeb) return 'web';
    return _enumName(defaultTargetPlatform).toLowerCase();
  }

  static String _enumName(Object v) {
    final raw = v.toString();
    final dot = raw.indexOf('.');
    if (dot >= 0 && dot + 1 < raw.length) return raw.substring(dot + 1);
    return raw;
  }
}

class _TrackingLocationFix {
  final double lat;
  final double lng;
  final double accuracyM;
  final double speedMps;
  final double headingDeg;
  final double altitudeM;

  const _TrackingLocationFix({
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.speedMps,
    required this.headingDeg,
    required this.altitudeM,
  });
}
