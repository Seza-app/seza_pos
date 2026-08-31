part of 'app_modules.dart';

const bool _airportUseRemoteBrandAssets = bool.fromEnvironment(
  'SEZA_REMOTE_BRAND_ASSETS',
  defaultValue: true,
);

class SezaAirportConnectScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String accessCode;
  final String token;
  final bool canTransfer;
  final Map<String, bool> serviceAccess;
  final double? walletBalanceHTG;

  const SezaAirportConnectScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.accessCode = '',
    this.token = '',
    this.canTransfer = true,
    this.serviceAccess = const <String, bool>{},
    this.walletBalanceHTG,
  });

  @override
  State<SezaAirportConnectScreen> createState() =>
      _SezaAirportConnectScreenState();
}

class _SezaAirportConnectScreenState extends State<SezaAirportConnectScreen> {
  static const String _airportModePrefsKey = 'seza_airport_mode_enabled_v1';
  static const List<String> _modes = <String>['arrivals', 'departures'];
  static const List<MapEntry<String, String>> _airports =
      <MapEntry<String, String>>[
        MapEntry<String, String>('CAP', 'Cap-Haitien'),
        MapEntry<String, String>('PAP', 'Port-au-Prince'),
        MapEntry<String, String>('CYA', 'Aux Cayes'),
        MapEntry<String, String>('JAK', 'Jacmel'),
      ];

  late final _AirportFlightApiService _api;
  final TextEditingController _flightNumberController = TextEditingController();

  bool _airportMode = true;
  bool _loading = false;
  String? _error;
  String _airport = 'CAP';
  String _mode = 'arrivals';
  String _provider = '--';
  DateTime _date = DateTime.now();
  DateTime? _updatedAt;
  List<_AirportFlight> _flights = <_AirportFlight>[];

  @override
  void initState() {
    super.initState();
    _api = _AirportFlightApiService();
    unawaited(_loadAirportMode());
    unawaited(_loadFlights());
  }

  @override
  void dispose() {
    _flightNumberController.dispose();
    super.dispose();
  }

  Future<void> _loadAirportMode() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _airportMode = prefs.getBool(_airportModePrefsKey) ?? true);
  }

  Future<void> _setAirportMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_airportModePrefsKey, value);
    if (!mounted) return;
    setState(() => _airportMode = value);
    _showSnack(
      value
          ? 'Airport Mode on: flight alerts and product suggestions enabled.'
          : 'Airport Mode off: flight board only.',
    );
  }

  Future<void> _loadFlights() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _api.fetchFlights(
        airport: _airport,
        mode: _mode,
        date: _fmtDate(_date),
        flightNumber: _flightNumberController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _flights = result.flights;
        _provider = result.provider;
        _updatedAt = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
    await _loadFlights();
  }

  String _fmtDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _fmtTime(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value.isEmpty ? '--' : value;
    final local = parsed.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  _AirportOffer _offerFor(_AirportFlight flight) {
    return _AirportOfferMatcher.match(flight);
  }

  List<_AirportFlight> get _triggerFlights {
    return _flights
        .where((flight) {
          final status = flight.status.toLowerCase();
          return status == 'landed' ||
              status == 'boarding' ||
              status == 'delayed';
        })
        .toList(growable: false);
  }

  int get _landedCount =>
      _flights.where((f) => f.status.toLowerCase() == 'landed').length;

  int get _delayedCount =>
      _flights.where((f) => f.status.toLowerCase().contains('delay')).length;

  int get _revenueCount => _triggerFlights.length;

  Future<void> _sellEsim(_AirportFlight flight) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SezaEsimAiraloScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          walletBalanceHTG: widget.walletBalanceHTG,
        ),
      ),
    );
  }

  Future<void> _sellTopUp(_AirportFlight flight) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResellerPOSScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          accessCode: widget.accessCode,
          token: widget.token,
          canTransfer: widget.canTransfer,
          serviceAccess: widget.serviceAccess,
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase();
    if (s == 'landed' || s == 'departed') return const Color(0xFF16A34A);
    if (s == 'boarding') return const Color(0xFF2563EB);
    if (s.contains('delay')) return const Color(0xFFF59E0B);
    if (s.contains('cancel')) return const Color(0xFFDC2626);
    return const Color(0xFF64748B);
  }

  _AirlineBrand _brandFor(_AirportFlight flight) {
    final airline = flight.airline.toLowerCase();
    final number = flight.flightNumber.toUpperCase();
    if (airline.contains('american') || number.startsWith('AA')) {
      return const _AirlineBrand(
        code: 'AA',
        label: 'American',
        logoUrl:
            'https://upload.wikimedia.org/wikipedia/commons/8/8e/AAirlines.png',
        background: Color(0xFFEEF2FF),
        foreground: Color(0xFF1D4ED8),
        accent: Color(0xFFDC2626),
      );
    }
    if (airline.contains('sunrise') || number.startsWith('S6')) {
      return const _AirlineBrand(
        code: 'S6',
        label: 'Sunrise',
        logoUrl:
            'https://upload.wikimedia.org/wikipedia/en/thumb/2/23/Sunrise_Airways_logo.svg/330px-Sunrise_Airways_logo.svg.png',
        background: Color(0xFFFFF7ED),
        foreground: Color(0xFFC2410C),
        accent: Color(0xFFF59E0B),
      );
    }
    if (airline.contains('ibc') || number.startsWith('II')) {
      return const _AirlineBrand(
        code: 'IBC',
        label: 'IBC',
        logoUrl:
            'https://upload.wikimedia.org/wikipedia/en/c/c9/IBC_Airways_Logo.png',
        background: Color(0xFFEFF6FF),
        foreground: Color(0xFF075985),
        accent: Color(0xFF0EA5E9),
      );
    }
    if (airline.contains('amerijet') || number.startsWith('M6')) {
      return const _AirlineBrand(
        code: 'M6',
        label: 'Amerijet',
        logoUrl:
            'https://upload.wikimedia.org/wikipedia/commons/9/97/AmeriJet_International_logo.png',
        background: Color(0xFFF0FDFA),
        foreground: Color(0xFF0F766E),
        accent: Color(0xFF14B8A6),
      );
    }
    if (airline.contains('tortug') || number.startsWith('TR')) {
      return const _AirlineBrand(
        code: 'TR',
        label: 'Tortug',
        logoUrl: '',
        background: Color(0xFFF5F3FF),
        foreground: Color(0xFF6D28D9),
        accent: Color(0xFF8B5CF6),
      );
    }
    return const _AirlineBrand(
      code: 'AIR',
      label: 'Airline',
      logoUrl: '',
      background: Color(0xFFF8FAFC),
      foreground: Color(0xFF334155),
      accent: Color(0xFF0EA5E9),
    );
  }

  @override
  Widget build(BuildContext context) {
    final alertFlight = _triggerFlights.isEmpty ? null : _triggerFlights.first;
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAFF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: const Text(
          'Airport Flight Tracker',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _loadFlights,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _loadFlights,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 22),
            children: [
              _heroPanel(),
              const SizedBox(height: 12),
              _airportModePanel(),
              const SizedBox(height: 10),
              if (_airportMode && alertFlight != null) ...[
                _salesAlert(alertFlight),
                const SizedBox(height: 10),
              ],
              _summaryPanel(),
              const SizedBox(height: 10),
              _filtersPanel(),
              if (_error != null) ...[
                const SizedBox(height: 10),
                _errorPanel(_error!),
              ],
              const SizedBox(height: 12),
              if (_flights.isEmpty && !_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'No flights found for this filter.',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                )
              else
                ..._flights.map(_flightCard),
            ],
          ),
        ),
      ),
    );
  }

  Widget _airportModePanel() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _panelDecoration(),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.flight_takeoff_rounded,
              color: Color(0xFF0EA5E9),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Airport Mode',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Flight activity drives fast eSIM and top-up offers.',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _airportMode,
            onChanged: _setAirportMode,
            activeColor: const Color(0xFF0EA5E9),
          ),
        ],
      ),
    );
  }

  Widget _salesAlert(_AirportFlight flight) {
    final offer = _offerFor(flight);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF7DD3FC)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.campaign_rounded, color: Color(0xFF0369A1)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _alertText(flight),
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  offer.reason,
                  style: const TextStyle(
                    color: Color(0xFF075985),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _alertText(_AirportFlight flight) {
    final from = flight.routeAirport.replaceAll(RegExp(r'\\s*\\([^)]*\\)'), '');
    final lower = flight.status.toLowerCase();
    if (lower == 'landed') {
      return 'Flight from $from landed. Offer visitor eSIM + Haiti top-up.';
    }
    if (lower == 'boarding') {
      return '${flight.flightNumber} boarding. Offer roaming eSIM before departure.';
    }
    return '${flight.flightNumber} delayed. Offer internet plan or quick recharge.';
  }

  Widget _heroPanel() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.asset(
              'assets/airport_flight_tracker_hero.png',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: const Color(0xFFE0F2FE),
                child: const Icon(
                  Icons.flight_takeoff_rounded,
                  size: 74,
                  color: Color(0xFF0284C7),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.04),
                    Colors.black.withValues(alpha: 0.50),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Airport Sales Mode',
                    style: TextStyle(
                      color: Color(0xFF075985),
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sell when flights move',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 24,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Match each flight to eSIM and top-up offers.',
                  style: TextStyle(
                    color: Color(0xFFE0F2FE),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryPanel() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_airports.firstWhere((a) => a.key == _airport).value} revenue board',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                'Source: $_provider',
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _metric(
                  'Flights',
                  '${_flights.length}',
                  Icons.flight_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _metric(
                  'Landed',
                  '$_landedCount',
                  Icons.flight_land_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _metric(
                  'Offers',
                  '$_revenueCount',
                  Icons.point_of_sale_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Delayed: $_delayedCount${_updatedAt == null ? '' : ' • Updated ${_updatedAt!.hour.toString().padLeft(2, '0')}:${_updatedAt!.minute.toString().padLeft(2, '0')}'}',
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF0EA5E9)),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtersPanel() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _panelDecoration(),
      child: Column(
        children: [
          Row(
            children: _modes
                .map((mode) {
                  final selected = _mode == mode;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        selected: selected,
                        showCheckmark: false,
                        label: Center(
                          child: Text(
                            mode == 'arrivals' ? 'Arrivals' : 'Departures',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        selectedColor: const Color(0xFF0EA5E9),
                        backgroundColor: const Color(0xFFF8FAFC),
                        onSelected: (_) {
                          setState(() => _mode = mode);
                          unawaited(_loadFlights());
                        },
                      ),
                    ),
                  );
                })
                .toList(growable: false),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _airport,
            decoration: const InputDecoration(labelText: 'Airport'),
            items: _airports
                .map(
                  (airport) => DropdownMenuItem<String>(
                    value: airport.key,
                    child: Text('${airport.value} (${airport.key})'),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value == null) return;
              setState(() => _airport = value);
              unawaited(_loadFlights());
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: Text(_fmtDate(_date)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 116,
                child: FilledButton.icon(
                  onPressed: _loading ? null : _loadFlights,
                  icon: _loading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded),
                  label: const Text('Load'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _flightNumberController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => unawaited(_loadFlights()),
            decoration: const InputDecoration(
              labelText: 'Flight number',
              hintText: 'AA 8197',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorPanel(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Color(0xFF991B1B),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _flightCard(_AirportFlight flight) {
    final offer = _offerFor(flight);
    final statusColor = _statusColor(flight.status);
    final brand = _brandFor(flight);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _airlineLogo(brand, flight),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${flight.flightNumber} • ${flight.airline}',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      flight.type == 'arrival'
                          ? 'From ${flight.routeAirport}'
                          : 'To ${flight.routeAirport}',
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              _statusBadge(flight.status, statusColor),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _timeBox('Scheduled', _fmtTime(flight.scheduledTime)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _timeBox(
                  'Estimated',
                  flight.actualTime.isEmpty
                      ? _fmtTime(flight.scheduledTime)
                      : _fmtTime(flight.actualTime),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _timeBox(
                  'Gate',
                  flight.gate.isEmpty ? '--' : flight.gate,
                ),
              ),
            ],
          ),
          if (_airportMode) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Suggested offer: ${offer.primary}',
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    offer.reason,
                    style: const TextStyle(
                      color: Color(0xFF0369A1),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: offer.products
                        .map(_offerChip)
                        .toList(growable: false),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _actionGrid(flight),
          ],
        ],
      ),
    );
  }

  Widget _airlineLogo(_AirlineBrand brand, _AirportFlight flight) {
    return SizedBox(
      width: 82,
      height: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _airlineLogoImage(brand),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: brand.accent.withValues(alpha: 0.24)),
              ),
            ),
          ),
          Positioned(
            right: -4,
            bottom: -4,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: brand.accent.withValues(alpha: 0.18),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                flight.type == 'arrival'
                    ? Icons.south_west_rounded
                    : Icons.north_east_rounded,
                color: brand.accent,
                size: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _airlineLogoImage(_AirlineBrand brand) {
    if (brand.logoUrl.isEmpty || !_airportUseRemoteBrandAssets) {
      return Container(
        color: brand.background,
        alignment: Alignment.center,
        child: _airlineLogoFallback(brand),
      );
    }

    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Image.network(
        brand.logoUrl,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (context, error, stackTrace) {
          return _airlineLogoFallback(brand);
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _airlineLogoFallback(brand);
        },
      ),
    );
  }

  Widget _airlineLogoFallback(_AirlineBrand brand) {
    return Text(
      brand.code,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: brand.foreground,
        fontWeight: FontWeight.w900,
        fontSize: brand.code.length > 2 ? 15 : 18,
      ),
    );
  }

  Widget _statusBadge(String status, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _timeBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _offerChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF1D4ED8),
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _actionGrid(_AirportFlight flight) {
    return Row(
      children: [
        Expanded(
          child: _actionButton(
            Icons.sim_card_rounded,
            'Sell eSIM',
            () => _sellEsim(flight),
            const Color(0xFF0EA5E9),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _actionButton(
            Icons.phone_android_rounded,
            'Sell Top-Up',
            () => _sellTopUp(flight),
            const Color(0xFF2563EB),
          ),
        ),
      ],
    );
  }

  Widget _actionButton(
    IconData icon,
    String label,
    VoidCallback onTap,
    Color color,
  ) {
    return SizedBox(
      height: 50,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  BoxDecoration _panelDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFDCEBFA)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x140EA5E9),
          blurRadius: 22,
          offset: Offset(0, 10),
        ),
      ],
    );
  }
}

class _AirportFlightApiService {
  static const String _configuredApiBase = String.fromEnvironment(
    'SEZA_AIRPORT_API_BASE_URL',
    defaultValue: String.fromEnvironment('SEZA_API_BASE_URL', defaultValue: ''),
  );

  List<String> get _apiBases {
    if (_configuredApiBase.trim().isNotEmpty) {
      return <String>[_configuredApiBase.trim()];
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return const <String>['http://127.0.0.1:3000', 'http://10.0.2.2:3000'];
    }
    return const <String>['http://127.0.0.1:3000'];
  }

  Future<_AirportFlightResult> fetchFlights({
    required String airport,
    required String mode,
    required String date,
    String flightNumber = '',
  }) async {
    final query = <String, String>{
      'airport': airport,
      'mode': mode,
      'date': date,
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
          final response = await http
              .get(uri)
              .timeout(const Duration(seconds: 8));
          final decoded = jsonDecode(response.body);
          if (decoded is! Map) {
            lastError = 'Airport API returned a non-object JSON payload.';
            continue;
          }
          final data = decoded.map((k, v) => MapEntry(k.toString(), v));
          if (response.statusCode != 200) {
            lastError =
                (data['error'] ??
                        data['details'] ??
                        'HTTP ${response.statusCode}')
                    .toString();
            continue;
          }
          final rows = data['flights'] is List
              ? data['flights'] as List
              : const [];
          return _AirportFlightResult(
            provider: (data['provider'] ?? '--').toString(),
            flights: rows
                .whereType<Map>()
                .map(
                  (row) => _AirportFlight.fromJson(
                    row.map((k, v) => MapEntry(k.toString(), v)),
                  ),
                )
                .toList(growable: false),
          );
        } catch (e) {
          lastError = 'Could not reach ${uri.origin}: $e';
        }
      }
    }

    throw Exception(lastError ?? 'Airport Connect is not reachable.');
  }
}

class _AirportFlightResult {
  final String provider;
  final List<_AirportFlight> flights;

  const _AirportFlightResult({required this.provider, required this.flights});
}

class _AirlineBrand {
  final String code;
  final String label;
  final String logoUrl;
  final Color background;
  final Color foreground;
  final Color accent;

  const _AirlineBrand({
    required this.code,
    required this.label,
    required this.logoUrl,
    required this.background,
    required this.foreground,
    required this.accent,
  });
}

class _AirportFlight {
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

  const _AirportFlight({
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

  factory _AirportFlight.fromJson(Map<String, dynamic> json) {
    String read(String key, [String fallback = '']) {
      final value = json[key];
      final text = value == null ? '' : value.toString().trim();
      return text.isEmpty ? fallback : text;
    }

    return _AirportFlight(
      airline: read('airline', 'Unknown airline'),
      flightNumber: read('flightNumber', 'Unknown flight'),
      type: read('type', 'arrival'),
      airport: read('airport'),
      routeAirport: read('routeAirport', 'Unknown route'),
      scheduledTime: read('scheduledTime'),
      actualTime: read('actualTime'),
      status: _AirportFlightStatus.normalize(read('status')),
      terminal: read('terminal'),
      gate: read('gate'),
    );
  }
}

class _AirportFlightStatus {
  static String normalize(String value) {
    final raw = value.trim().toLowerCase();
    if (raw.contains('land')) return 'Landed';
    if (raw.contains('board')) return 'Boarding';
    if (raw.contains('depart')) return 'Departed';
    if (raw.contains('delay')) return 'Delayed';
    if (raw.contains('cancel')) return 'Cancelled';
    if (raw.contains('time')) return 'On Time';
    if (raw.contains('schedule')) return 'On Time';
    return value.trim().isEmpty ? 'On Time' : value.trim();
  }
}

class _AirportOffer {
  final String primary;
  final String reason;
  final List<String> products;

  const _AirportOffer({
    required this.primary,
    required this.reason,
    required this.products,
  });
}

class _AirportOfferMatcher {
  static _AirportOffer match(_AirportFlight flight) {
    final route = flight.routeAirport.toLowerCase();
    final status = flight.status.toLowerCase();

    if (status.contains('delay')) {
      return const _AirportOffer(
        primary: 'Internet plan + quick recharge',
        reason:
            'Delayed passengers are waiting and need data, calls, and quick recharge.',
        products: ['Data top-up', 'Digicel top-up', 'Natcom top-up'],
      );
    }

    if (_containsAny(route, const [
      'miami',
      'usa',
      'united states',
      'mco',
      'fll',
      'jfk',
    ])) {
      return const _AirportOffer(
        primary: 'USA visitor eSIM + Haiti top-up',
        reason:
            'USA route detected. Match travelers with Haiti connectivity and USA roaming options.',
        products: ['Haiti eSIM', 'USA roaming eSIM', 'Digicel/Natcom top-up'],
      );
    }

    if (_containsAny(route, const [
      'canada',
      'montreal',
      'toronto',
      'yul',
      'yyz',
    ])) {
      return const _AirportOffer(
        primary: 'Canada/Haiti travel plan',
        reason:
            'Canada route detected. Offer cross-border travel data and local Haiti top-up.',
        products: ['Canada eSIM', 'Haiti eSIM', 'Travel top-up'],
      );
    }

    if (_containsAny(route, const [
      'port-au-prince',
      'pap',
      'cap-haitien',
      'haiti',
    ])) {
      return const _AirportOffer(
        primary: 'Local Haiti top-up',
        reason:
            'Domestic route. Most passengers need fast Digicel or Natcom recharge.',
        products: ['Digicel top-up', 'Natcom top-up', 'Data bundle'],
      );
    }

    return const _AirportOffer(
      primary: 'Travel eSIM + local top-up',
      reason:
          'International passenger flow. Lead with internet access, then offer local recharge.',
      products: ['Travel eSIM', 'Haiti top-up'],
    );
  }

  static bool _containsAny(String value, List<String> needles) {
    return needles.any(value.contains);
  }
}
