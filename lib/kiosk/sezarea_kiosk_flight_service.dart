import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

abstract interface class SezareaKioskFlightDataSource {
  Future<SezareaKioskFlightResult> fetchFlights({
    required String airport,
    required String mode,
    required DateTime date,
    String flightNumber = '',
  });
}

class SezareaKioskFlightService implements SezareaKioskFlightDataSource {
  SezareaKioskFlightService({http.Client? client})
    : _client = client ?? http.Client();

  static const String _configuredApiBase = String.fromEnvironment(
    'SEZA_AIRPORT_API_BASE_URL',
    defaultValue: String.fromEnvironment('SEZA_API_BASE_URL', defaultValue: ''),
  );

  final http.Client _client;

  List<String> get _apiBases {
    final configured = _configuredApiBase.trim();
    if (configured.isNotEmpty) return <String>[configured];

    final bases = <String>{};
    if (kIsWeb && Uri.base.hasAuthority) {
      bases.add(Uri.base.origin);
      // When another kiosk display opens the web app over the LAN, loopback
      // points at that display rather than at the Sezarea host. Reuse the page
      // host on Airport Connect's port so the same build works on both.
      if (Uri.base.scheme == 'http' && Uri.base.host.isNotEmpty) {
        bases.add(Uri(scheme: 'http', host: Uri.base.host, port: 3000).origin);
      }
    }
    bases.add('http://127.0.0.1:3000');
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      bases.add('http://10.0.2.2:3000');
    }
    return bases.toList(growable: false);
  }

  @override
  Future<SezareaKioskFlightResult> fetchFlights({
    required String airport,
    required String mode,
    required DateTime date,
    String flightNumber = '',
  }) async {
    final query = <String, String>{
      'airport': airport.trim().toUpperCase(),
      'mode': mode,
      'date': _formatDate(date),
      if (flightNumber.trim().isNotEmpty) 'flightNumber': flightNumber.trim(),
    };
    const paths = <String>['/api/airport-connect/flights', '/api/flights'];
    String? lastError;

    for (final base in _apiBases) {
      for (final path in paths) {
        final uri = Uri.parse(
          base,
        ).resolve(path).replace(queryParameters: query);
        try {
          final response = await _client
              .get(uri)
              .timeout(const Duration(seconds: 8));
          final decoded = jsonDecode(response.body);
          if (decoded is! Map) {
            lastError = 'Airport API returned an invalid response.';
            continue;
          }
          final data = decoded.map((key, value) => MapEntry('$key', value));
          if (response.statusCode != 200) {
            lastError =
                (data['error'] ??
                        data['details'] ??
                        'Airport API HTTP ${response.statusCode}')
                    .toString();
            continue;
          }
          final rows = data['flights'] is List
              ? data['flights'] as List
              : const <Object?>[];
          return SezareaKioskFlightResult(
            airport: (data['airport'] ?? airport).toString(),
            mode: (data['mode'] ?? mode).toString(),
            provider: (data['provider'] ?? 'unknown').toString(),
            usedMockData: data['usedMockData'] == true,
            cached: data['cached'] == true,
            flights: rows
                .whereType<Map>()
                .map(
                  (row) => SezareaKioskFlight.fromJson(
                    row.map((key, value) => MapEntry('$key', value)),
                  ),
                )
                .toList(growable: false),
          );
        } on FormatException {
          lastError = 'Airport API returned unreadable flight data.';
        } catch (error) {
          lastError = 'Could not reach ${uri.origin}: $error';
        }
      }
    }

    throw SezareaKioskFlightException(
      lastError ?? 'Airport Connect is not reachable.',
    );
  }

  static String _formatDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

@immutable
class SezareaKioskFlightResult {
  const SezareaKioskFlightResult({
    required this.airport,
    required this.mode,
    required this.provider,
    required this.usedMockData,
    required this.cached,
    required this.flights,
  });

  final String airport;
  final String mode;
  final String provider;
  final bool usedMockData;
  final bool cached;
  final List<SezareaKioskFlight> flights;
}

@immutable
class SezareaKioskFlight {
  const SezareaKioskFlight({
    required this.airline,
    required this.flightNumber,
    required this.type,
    required this.airport,
    required this.routeAirport,
    required this.scheduledTime,
    required this.actualTime,
    required this.status,
    required this.terminal,
    required this.gate,
  });

  factory SezareaKioskFlight.fromJson(Map<String, dynamic> json) {
    String read(String key, [String fallback = '']) {
      final value = json[key];
      final text = value == null ? '' : value.toString().trim();
      return text.isEmpty ? fallback : text;
    }

    return SezareaKioskFlight(
      airline: read('airline', 'Compagnie aérienne'),
      flightNumber: read('flightNumber', 'Vol'),
      type: read('type', 'arrival'),
      airport: read('airport'),
      routeAirport: read('routeAirport', 'Destination à confirmer'),
      scheduledTime: read('scheduledTime'),
      actualTime: read('actualTime'),
      status: SezareaKioskFlightStatus.normalize(read('status')),
      terminal: read('terminal'),
      gate: read('gate'),
    );
  }

  final String airline;
  final String flightNumber;
  final String type;
  final String airport;
  final String routeAirport;
  final String scheduledTime;
  final String actualTime;
  final String status;
  final String terminal;
  final String gate;
}

abstract final class SezareaKioskFlightStatus {
  static String normalize(String value) {
    final raw = value.trim().toLowerCase();
    if (raw.contains('land')) return 'Landed';
    if (raw.contains('board')) return 'Boarding';
    if (raw.contains('depart')) return 'Departed';
    if (raw.contains('delay')) return 'Delayed';
    if (raw.contains('cancel')) return 'Cancelled';
    if (raw.contains('time') || raw.contains('schedule')) return 'On Time';
    return value.trim().isEmpty ? 'On Time' : value.trim();
  }
}

class SezareaKioskFlightException implements Exception {
  const SezareaKioskFlightException(this.message);

  final String message;

  @override
  String toString() => message;
}
