import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:seza_pos/config/seza_backend_config.dart';

class SezaApiException implements Exception {
  final int? statusCode;
  final String message;
  final String? endpoint;
  final Map<String, dynamic>? body;

  SezaApiException(this.message, {this.statusCode, this.endpoint, this.body});

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;
  bool get isTimeout => statusCode == null && message.contains('Timeout');
  bool get isNetwork => statusCode == null;

  @override
  String toString() => 'SezaApiException($statusCode): $message';
}

class SezaApiResult {
  final int statusCode;
  final Map<String, dynamic> body;

  SezaApiResult({required this.statusCode, required this.body});

  bool get isOk => statusCode >= 200 && statusCode < 300 && body['ok'] != false;
  String? get errorMessage =>
      (body['error'] ?? body['message'])?.toString().trim();
}

class SezaApiClient {
  static const String defaultBaseUrl = SezaBackendConfig.apiBase;

  final String baseUrl;
  final String? sessionToken;
  final String? resellerId;
  final Duration defaultTimeout;
  final http.Client _http;

  SezaApiClient({
    this.baseUrl = defaultBaseUrl,
    this.sessionToken,
    this.resellerId,
    this.defaultTimeout = const Duration(seconds: 20),
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  SezaApiClient copyWith({String? sessionToken, String? resellerId}) {
    return SezaApiClient(
      baseUrl: baseUrl,
      sessionToken: sessionToken ?? this.sessionToken,
      resellerId: resellerId ?? this.resellerId,
      defaultTimeout: defaultTimeout,
      httpClient: _http,
    );
  }

  void close() => _http.close();

  static String newIdempotencyKey() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  Map<String, String> _buildHeaders({
    bool json = true,
    String? idempotencyKey,
    Map<String, String>? extra,
  }) {
    final headers = <String, String>{
      if (json) 'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if ((sessionToken ?? '').trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer $sessionToken';
    }
    if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty) {
      headers['Idempotency-Key'] = idempotencyKey;
    }
    if (extra != null) headers.addAll(extra);
    return headers;
  }

  Future<SezaApiResult> get(
    String path, {
    Map<String, String>? query,
    Duration? timeout,
    Map<String, String>? headers,
  }) async {
    final base = Uri.parse('$baseUrl$path');
    final uri = (query == null || query.isEmpty)
        ? base
        : base.replace(
            queryParameters: {...base.queryParametersAll, ...query},
          );
    try {
      final resp = await _http
          .get(uri, headers: _buildHeaders(json: false, extra: headers))
          .timeout(timeout ?? defaultTimeout);
      return _decode(resp);
    } on TimeoutException {
      throw SezaApiException('Timeout', endpoint: path);
    }
  }

  Future<SezaApiResult> post(
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    Duration? timeout,
    Map<String, String>? headers,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final resp = await _http
          .post(
            uri,
            headers: _buildHeaders(
              idempotencyKey: idempotencyKey,
              extra: headers,
            ),
            body: jsonEncode(body ?? <String, dynamic>{}),
          )
          .timeout(timeout ?? defaultTimeout);
      return _decode(resp);
    } on TimeoutException {
      throw SezaApiException('Timeout', endpoint: path);
    }
  }

  Future<SezaApiResult> postOnce({
    required List<String> endpoints,
    required Map<String, dynamic> body,
    required String idempotencyKey,
    Duration? timeout,
  }) async {
    String? lastErr;
    int? lastStatus;
    for (final ep in endpoints) {
      try {
        final result = await post(
          ep,
          body: body,
          idempotencyKey: idempotencyKey,
          timeout: timeout,
        );
        if (result.isOk) return result;
        lastErr = result.errorMessage ?? 'HTTP ${result.statusCode} sur $ep';
        lastStatus = result.statusCode;
        if (result.statusCode == 401 || result.statusCode == 403) break;
      } on SezaApiException catch (e) {
        if (e.isTimeout) {
          lastErr = e.message;
          break;
        }
        lastErr = e.message;
      }
    }
    throw SezaApiException(
      lastErr ?? 'All endpoints failed',
      statusCode: lastStatus,
    );
  }

  SezaApiResult _decode(http.Response resp) {
    Map<String, dynamic> body;
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) {
        body = decoded;
      } else if (decoded is Map) {
        body = Map<String, dynamic>.from(decoded);
      } else {
        body = <String, dynamic>{'raw': decoded};
      }
    } catch (_) {
      body = <String, dynamic>{
        'ok': false,
        'error': 'Réponse non-JSON (${resp.statusCode}).',
      };
    }
    return SezaApiResult(statusCode: resp.statusCode, body: body);
  }
}
