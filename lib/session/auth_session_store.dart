import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class AuthSession {
  final String resellerId;
  final String agentName;
  final String accessCode;
  final String token;
  final String sessionToken;
  final bool canTransfer;
  final Map<String, bool> serviceAccess;
  final double? walletBalanceHTG;

  const AuthSession({
    required this.resellerId,
    required this.agentName,
    required this.accessCode,
    required this.token,
    required this.sessionToken,
    required this.canTransfer,
    required this.serviceAccess,
    this.walletBalanceHTG,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'resellerId': resellerId,
    'agentName': agentName,
    'accessCode': accessCode,
    'token': token,
    'sessionToken': sessionToken,
    'canTransfer': canTransfer,
    'serviceAccess': serviceAccess,
    'walletBalanceHTG': walletBalanceHTG,
  };

  static AuthSession? fromJson(Map<String, dynamic> json) {
    final resellerId = (json['resellerId'] ?? '').toString().trim();
    if (resellerId.isEmpty) return null;

    final rawAccess = json['serviceAccess'];
    final serviceAccess = <String, bool>{};
    if (rawAccess is Map) {
      rawAccess.forEach((key, value) {
        final serviceKey = key.toString().trim();
        if (serviceKey.isNotEmpty) serviceAccess[serviceKey] = value == true;
      });
    }

    final token = (json['token'] ?? '').toString();
    final sessionToken = (json['sessionToken'] ?? token).toString();
    final balance = json['walletBalanceHTG'];

    return AuthSession(
      resellerId: resellerId,
      agentName: (json['agentName'] ?? '').toString(),
      accessCode: (json['accessCode'] ?? '').toString(),
      token: token,
      sessionToken: sessionToken,
      canTransfer: json['canTransfer'] == true,
      serviceAccess: serviceAccess,
      walletBalanceHTG: balance is num ? balance.toDouble() : null,
    );
  }
}

class AuthSessionStore {
  static const String _sessionKey = 'sezapay_auth_session_v1';

  static Future<void> save(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
  }

  static Future<AuthSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw == null || raw.trim().isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return AuthSession.fromJson(decoded);
      if (decoded is Map) {
        return AuthSession.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      await clear();
    }
    return null;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }
}
