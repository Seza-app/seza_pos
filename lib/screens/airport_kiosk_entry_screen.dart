import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:seza_pos/kiosk/sezarea_kiosk_flight_service.dart';
import 'package:seza_pos/kiosk/sezarea_kiosk_screensaver.dart';
import 'package:seza_pos/screens/app_modules.dart'
    show SezaEsimAiraloScreen, ResellerPOSScreen;
import 'package:seza_pos/screens/sezarea_kiosk_flight_board_screen.dart';

/// The public first screen for the web-only airport kiosk. It deliberately
/// keeps the three visitor service integrations separate from the Sezarea app.
class AirportKioskEntryScreen extends StatefulWidget {
  const AirportKioskEntryScreen({
    super.key,
    this.idleTimeout = const Duration(seconds: 45),
    this.startsInScreenSaver = true,
    this.flightDataSource,
  });

  final Duration idleTimeout;
  final bool startsInScreenSaver;
  final SezareaKioskFlightDataSource? flightDataSource;

  @override
  State<AirportKioskEntryScreen> createState() =>
      _AirportKioskEntryScreenState();
}

class _AirportKioskEntryScreenState extends State<AirportKioskEntryScreen> {
  bool _openingOption = false;
  late bool _screenSaverActive;
  bool _startingKiosk = false;
  bool _guardHomeInput = false;
  Timer? _idleTimer;
  Timer? _startKioskTimer;
  Timer? _homeInputGuardTimer;
  final ScrollController _scrollController = ScrollController();
  final FocusNode _interactionFocusNode = FocusNode(
    debugLabel: 'Sezarea kiosk interaction monitor',
  );
  DateTime _lastActivity = DateTime.fromMillisecondsSinceEpoch(0);

  static const _resellerId = 'airport-kiosk';
  static const _agentName = 'Airport Kiosk';
  @override
  void initState() {
    super.initState();
    _screenSaverActive = widget.startsInScreenSaver;
    if (!_screenSaverActive) _restartIdleTimer();
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _startKioskTimer?.cancel();
    _homeInputGuardTimer?.cancel();
    _interactionFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF06152D),
    body: KeyboardListener(
      focusNode: _interactionFocusNode,
      autofocus: true,
      onKeyEvent: (_) => _recordActivity(force: true, startsKiosk: true),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _recordActivity(force: true),
        onPointerHover: (_) => _recordActivity(),
        onPointerMove: (_) => _recordActivity(),
        onPointerSignal: (_) => _recordActivity(force: true),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 650),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _screenSaverActive
                  ? SezareaKioskScreenSaver(
                      key: const ValueKey('sezarea-kiosk-idle'),
                      onStart: () =>
                          _recordActivity(force: true, startsKiosk: true),
                    )
                  : SafeArea(
                      key: const ValueKey('sezarea-kiosk-home'),
                      child: _kioskHome(),
                    ),
            ),
            if (_guardHomeInput)
              const Positioned.fill(
                child: AbsorbPointer(
                  child: ColoredBox(color: Colors.transparent),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _kioskHome() => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      return ColoredBox(
        color: const Color(0xFFF4F8FF),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: ListView(
              key: const Key('airport-kiosk-home-scroll'),
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                wide ? 36 : 20,
                wide ? 28 : 18,
                wide ? 36 : 20,
                36,
              ),
              children: [
                const _KioskReferenceHeader(),
                SizedBox(height: wide ? 28 : 20),
                IgnorePointer(
                  ignoring: _openingOption,
                  child: _serviceOptions(wide),
                ),
                SizedBox(height: wide ? 28 : 18),
                const _DiscoverHaitiBanner(),
                SizedBox(height: wide ? 24 : 18),
                const _KioskUtilityFooter(),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _serviceOptions(bool wide) {
    final options = <Widget>[
      _KioskServiceCard(
        key: const Key('airport-flight-status-action'),
        icon: Icons.flight_rounded,
        title: 'Flight Status',
        description: 'Arrivals, departures, gates, and live airport updates.',
        color: const Color(0xFF1261D8),
        imageAsset: 'assets/airport_service_flights.jpg',
        darkOverlay: true,
        onTap: () => _open(
          SezareaKioskFlightBoardScreen(
            dataSource: widget.flightDataSource,
            initialAirport: 'PAP',
          ),
        ),
      ),
      _KioskServiceCard(
        key: const Key('airport-esim-action'),
        icon: Icons.sim_card_rounded,
        title: 'eSIM',
        description: 'Browse visitor data plans and eSIM instructions.',
        color: const Color(0xFF5745C8),
        imageAsset: 'assets/airport_service_esim.jpg',
        onTap: () => _open(
          const SezaEsimAiraloScreen(
            resellerId: _resellerId,
            agentName: _agentName,
          ),
        ),
      ),
      _KioskServiceCard(
        key: const Key('airport-top-up-action'),
        icon: Icons.phone_android_rounded,
        title: 'Top Up',
        description: 'Start a mobile recharge from the airport kiosk.',
        color: const Color(0xFF087D74),
        imageAsset: 'assets/airport_service_topup.jpg',
        onTap: () => _open(
          const ResellerPOSScreen(
            resellerId: _resellerId,
            agentName: _agentName,
            accessCode: _resellerId,
            token: '',
            canTransfer: false,
            serviceAccess: {'topup': true, 'esim': true},
          ),
        ),
      ),
    ];

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < options.length; index++) ...[
            if (index > 0) const SizedBox(width: 18),
            Expanded(child: options[index]),
          ],
        ],
      );
    }

    return Column(
      children: [
        for (var index = 0; index < options.length; index++) ...[
          if (index > 0) const SizedBox(height: 16),
          options[index],
        ],
      ],
    );
  }

  void _recordActivity({bool force = false, bool startsKiosk = false}) {
    if (_screenSaverActive) {
      if (!startsKiosk || _startingKiosk) return;
      _startingKiosk = true;
      _idleTimer?.cancel();
      _startKioskTimer?.cancel();
      _homeInputGuardTimer?.cancel();
      _startKioskTimer = Timer(const Duration(milliseconds: 150), () {
        if (!mounted) return;
        setState(() {
          _screenSaverActive = false;
          _startingKiosk = false;
          _guardHomeInput = true;
        });
        _homeInputGuardTimer = Timer(const Duration(milliseconds: 700), () {
          if (mounted) setState(() => _guardHomeInput = false);
        });
        _lastActivity = DateTime.now();
        _restartIdleTimer();
      });
      return;
    }
    if (_openingOption) return;
    final now = DateTime.now();
    if (!force &&
        now.difference(_lastActivity) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastActivity = now;
    _restartIdleTimer();
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(widget.idleTimeout, _enterScreenSaver);
  }

  void _enterScreenSaver() {
    if (!mounted || _openingOption || _screenSaverActive) return;
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _idleTimer?.cancel();
    _startKioskTimer?.cancel();
    _homeInputGuardTimer?.cancel();
    setState(() {
      _screenSaverActive = true;
      _startingKiosk = false;
      _guardHomeInput = false;
    });
  }

  void _returnToTop() {
    if (!mounted || _openingOption || !_scrollController.hasClients) return;
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reducedMotion) {
      _scrollController.jumpTo(0);
    } else {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _open(Widget screen) async {
    if (_openingOption) return;
    _idleTimer?.cancel();
    setState(() => _openingOption = true);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) {
      setState(() => _openingOption = false);
      _returnToTop();
      _restartIdleTimer();
    }
  }
}

class _KioskReferenceHeader extends StatefulWidget {
  const _KioskReferenceHeader();

  @override
  State<_KioskReferenceHeader> createState() => _KioskReferenceHeaderState();
}

class _KioskReferenceHeaderState extends State<_KioskReferenceHeader> {
  static final Uri _weatherUri =
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '18.5944',
        'longitude': '-72.3074',
        'current': 'temperature_2m,weather_code',
        'timezone': 'America/Port-au-Prince',
      });

  Timer? _clockTimer;
  Timer? _weatherTimer;
  DateTime _now = DateTime.now();
  int? _temperatureC;
  int? _weatherCode;
  bool _locatingAirport = false;
  String _airportLocation = 'Retrieve airport location';

  static const _airports = <_AirportCoordinate>[
    _AirportCoordinate(
      'Toussaint Louverture International Airport',
      18.5799,
      -72.2925,
    ),
    _AirportCoordinate('Cap-Haïtien International Airport', 19.733, -72.1947),
    _AirportCoordinate('Jacmel Airport', 18.2411, -72.5185),
    _AirportCoordinate('Antoine-Simon Airport', 18.2711, -73.7883),
    _AirportCoordinate('Jérémie Airport', 18.6631, -74.1703),
  ];

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _weatherTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => unawaited(_loadWeather()),
    );
    unawaited(_loadWeather());
    unawaited(_restoreAirportLocation());
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _weatherTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadWeather() async {
    try {
      final response = await http
          .get(_weatherUri)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return;
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) return;
      final current = payload['current'];
      if (current is! Map) return;
      final temperature = current['temperature_2m'];
      final code = current['weather_code'];
      if (!mounted || temperature is! num || code is! num) return;
      setState(() {
        _temperatureC = temperature.round();
        _weatherCode = code.round();
      });
    } catch (_) {
      // Keep the explicit unavailable state when the weather service is offline.
    }
  }

  Future<void> _restoreAirportLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        await _retrieveAirportLocation(requestPermission: false);
      }
    } catch (_) {
      // Browsers without geolocation keep the explicit retrieve action.
    }
  }

  Future<void> _retrieveAirportLocation({bool requestPermission = true}) async {
    if (_locatingAirport) return;
    setState(() {
      _locatingAirport = true;
      _airportLocation = 'Locating nearby airport…';
    });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const PermissionDeniedException('Location permission denied');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final airport = _nearestAirport(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() => _airportLocation = airport);
    } catch (_) {
      if (!mounted) return;
      setState(() => _airportLocation = 'Airport location unavailable');
    } finally {
      if (mounted) setState(() => _locatingAirport = false);
    }
  }

  String _nearestAirport(double latitude, double longitude) {
    var closest = _airports.first;
    var closestDistance = double.infinity;
    for (final airport in _airports) {
      final distance = _distanceKm(
        latitude,
        longitude,
        airport.latitude,
        airport.longitude,
      );
      if (distance < closestDistance) {
        closest = airport;
        closestDistance = distance;
      }
    }
    return closestDistance <= 80 ? closest.name : 'Nearest: ${closest.name}';
  }

  double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusKm = 6371.0;
    final latDelta = (lat2 - lat1) * math.pi / 180;
    final lonDelta = (lon2 - lon1) * math.pi / 180;
    final a =
        math.sin(latDelta / 2) * math.sin(latDelta / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(lonDelta / 2) *
            math.sin(lonDelta / 2);
    return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 620;
      final horizontal = compact ? 20.0 : 34.0;
      return Semantics(
        container: true,
        label:
            'Welcome to Sezarea Kiosk. Port-au-Prince weather and local time.',
        child: Container(
          key: const Key('airport-reference-header'),
          height: compact ? 500 : 405,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x24144C8B),
                blurRadius: 28,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/airport_kiosk_header.jpg',
                  fit: BoxFit.cover,
                  alignment: compact
                      ? const Alignment(0.33, 0)
                      : Alignment.center,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0xF8F8FBFF),
                        Color(0xDDF8FBFF),
                        Color(0x48F8FBFF),
                        Color(0x00FFFFFF),
                      ],
                      stops: [0, 0.24, 0.5, 0.7],
                    ),
                  ),
                ),
                Positioned(
                  left: horizontal,
                  right: horizontal,
                  top: compact ? 24 : 28,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome to',
                        style: TextStyle(
                          color: const Color(0xFF465A78),
                          fontSize: compact ? 24 : 30,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Sezarea Kiosk',
                        maxLines: 1,
                        style: TextStyle(
                          color: const Color(0xFF0A2B62),
                          fontSize: compact ? 34 : 46,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.9,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Semantics(
                        button: true,
                        label: _airportLocation,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: const Key('airport-location-control'),
                            onTap: _locatingAirport
                                ? null
                                : _retrieveAirportLocation,
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_locatingAirport)
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF1256D8),
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.location_on_rounded,
                                      color: Color(0xFF1256D8),
                                      size: 18,
                                    ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      _airportLocation,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF173E76),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Your smart airport companion',
                        style: TextStyle(
                          color: const Color(0xFF52657F),
                          fontSize: compact ? 16 : 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: horizontal,
                  right: horizontal,
                  bottom: compact ? 22 : 28,
                  child: SizedBox(
                    height: 166,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: compact ? 1 : 5,
                          child: _WeatherPanel(
                            temperatureC: _temperatureC,
                            weatherCode: _weatherCode,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: compact ? 1 : 4,
                          child: _TimePanel(now: _now),
                        ),
                        if (!compact) const Spacer(flex: 13),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _WeatherPanel extends StatelessWidget {
  const _WeatherPanel({required this.temperatureC, required this.weatherCode});

  final int? temperatureC;
  final int? weatherCode;

  String get _condition {
    final code = weatherCode;
    if (code == null) return 'Weather unavailable';
    if (code == 0) return 'Clear sky';
    if (code <= 3) return 'Partly cloudy';
    if (code <= 48) return 'Foggy';
    if (code <= 67) return 'Rain';
    if (code <= 77) return 'Snow';
    if (code <= 82) return 'Rain showers';
    return 'Thunderstorms';
  }

  IconData get _icon {
    final code = weatherCode;
    if (code == null) return Icons.cloud_outlined;
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 3) return Icons.wb_cloudy_rounded;
    if (code <= 48) return Icons.foggy;
    if (code <= 82) return Icons.water_drop_rounded;
    return Icons.thunderstorm_rounded;
  }

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 154),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xF2FFFFFF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xC9FFFFFF)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1510325C),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Port-au-Prince',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Color(0xFF19345F),
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Icon(_icon, color: const Color(0xFFFFC933), size: 30),
              const SizedBox(width: 8),
              Text(
                temperatureC == null ? '—°C' : '$temperatureC°C',
                key: const Key('airport-weather-temperature'),
                maxLines: 1,
                style: const TextStyle(
                  color: Color(0xFF092B64),
                  fontSize: 31,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.8,
                ),
              ),
            ],
          ),
        ),
        Text(
          _condition,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
        const Text(
          'Weather by Open-Meteo',
          style: TextStyle(color: Color(0xFF8794A8), fontSize: 9),
        ),
      ],
    ),
  );
}

class _TimePanel extends StatelessWidget {
  const _TimePanel({required this.now});

  final DateTime now;

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final minute = now.minute.toString().padLeft(2, '0');
    final period = now.hour < 12 ? 'AM' : 'PM';

    return Container(
      constraints: const BoxConstraints(minHeight: 154),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF183976), Color(0xFF0B2361)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x35102F70),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$hour:$minute',
                  key: const Key('airport-current-time'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 31,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(width: 5),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    period,
                    style: const TextStyle(
                      color: Color(0xFFDCE8FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${_months[now.month - 1]} ${now.day}, ${now.year}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            _weekdays[now.weekday - 1],
            style: const TextStyle(
              color: Color(0xFFDCE8FF),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AirportCoordinate {
  const _AirportCoordinate(this.name, this.latitude, this.longitude);

  final String name;
  final double latitude;
  final double longitude;
}

class _KioskServiceCard extends StatelessWidget {
  const _KioskServiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.imageAsset,
    required this.onTap,
    this.darkOverlay = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final String imageAsset;
  final VoidCallback onTap;
  final bool darkOverlay;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$title. $description',
    child: Container(
      height: 374,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F163D70),
            blurRadius: 24,
            offset: Offset(0, 11),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(25),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                imageAsset,
                fit: BoxFit.cover,
                alignment: title == 'Top Up'
                    ? const Alignment(0.35, 0)
                    : Alignment.center,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: darkOverlay
                        ? const [
                            Color(0xE90A2D60),
                            Color(0xB90A2D60),
                            Color(0x280A2D60),
                            Color(0xA10A2D60),
                          ]
                        : const [
                            Color(0xFAFFFFFF),
                            Color(0xEFFFFFFF),
                            Color(0x3DFFFFFF),
                            Color(0x170B2550),
                          ],
                    stops: const [0, 0.34, 0.72, 1],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: darkOverlay
                                ? const Color(0xFFE6F2FF)
                                : color,
                            borderRadius: BorderRadius.circular(17),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1F0B2550),
                                blurRadius: 12,
                                offset: Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Icon(
                            icon,
                            color: darkOverlay
                                ? const Color(0xFF1261D8)
                                : Colors.white,
                            size: 31,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: darkOverlay
                                  ? Colors.white
                                  : const Color(0xFF102B59),
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 17),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 245),
                      child: Text(
                        description,
                        style: TextStyle(
                          color: darkOverlay
                              ? const Color(0xFFF1F7FF)
                              : const Color(0xFF233E69),
                          fontSize: 16,
                          height: 1.38,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: darkOverlay
                              ? const Color(0xD91B4F90)
                              : const Color(0xEFFFFFFF),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: darkOverlay ? Colors.white : color,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DiscoverHaitiBanner extends StatelessWidget {
  const _DiscoverHaitiBanner();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 620;
      return Semantics(
        container: true,
        image: true,
        label:
            'Discover Haiti. Rich culture, beautiful beaches, warm people, unforgettable experiences.',
        child: Container(
          key: const Key('discover-haiti-banner'),
          height: compact ? 300 : 236,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(27),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22143D6A),
                blurRadius: 24,
                offset: Offset(0, 11),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/discover_haiti_banner.jpg',
                  fit: BoxFit.cover,
                  alignment: compact
                      ? const Alignment(0.56, 0)
                      : Alignment.center,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: compact
                          ? const [
                              Color(0xF4F7FCFF),
                              Color(0xDDF7FCFF),
                              Color(0x4DF7FCFF),
                            ]
                          : const [
                              Color(0xFFF8FCFF),
                              Color(0xE8F8FCFF),
                              Color(0x79F8FCFF),
                              Color(0x00FFFFFF),
                            ],
                      stops: compact
                          ? const [0, 0.55, 1]
                          : const [0, 0.27, 0.5, 0.72],
                    ),
                  ),
                ),
                Positioned(
                  left: compact ? 22 : 32,
                  top: compact ? 24 : 30,
                  width: compact ? 235 : 315,
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Discover Haiti',
                        style: TextStyle(
                          color: Color(0xFF0B2858),
                          fontSize: 29,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Rich culture. Beautiful beaches.\nWarm people. Unforgettable experiences.',
                        style: TextStyle(
                          color: Color(0xFF243E68),
                          fontSize: 16,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 18,
                  bottom: 17,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xD9143D70),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.pause_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 11,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var index = 0; index < 5; index++) ...[
                        if (index > 0) const SizedBox(width: 7),
                        Container(
                          width: index == 0 ? 10 : 8,
                          height: index == 0 ? 10 : 8,
                          decoration: BoxDecoration(
                            color: index == 0
                                ? const Color(0xFF1768F2)
                                : const Color(0xCDE9F1FA),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _KioskUtilityFooter extends StatelessWidget {
  const _KioskUtilityFooter();

  @override
  Widget build(BuildContext context) => Wrap(
    key: const Key('airport-utility-footer'),
    alignment: WrapAlignment.spaceBetween,
    runAlignment: WrapAlignment.center,
    spacing: 14,
    runSpacing: 12,
    children: [
      _KioskUtilityPill(
        icon: Icons.headset_mic_outlined,
        label: 'Need help?',
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Need help?'),
            content: const Text(
              'Please contact the airport kiosk assistance desk.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
      const _KioskUtilityPill(
        icon: Icons.verified_user_outlined,
        label: 'Secure & Trusted',
      ),
      _KioskUtilityPill(
        icon: Icons.print_outlined,
        label: 'Receipt / Reprint',
        onTap: () => ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Receipt reprint is available after a completed transaction.',
            ),
          ),
        ),
      ),
    ],
  );
}

class _KioskUtilityPill extends StatelessWidget {
  const _KioskUtilityPill({
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(28),
    elevation: 0,
    shadowColor: const Color(0x24152F55),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        constraints: const BoxConstraints(minHeight: 58, minWidth: 180),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFFE2EAF5)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x10152F55),
              blurRadius: 15,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF52637D), size: 23),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF52637D),
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
