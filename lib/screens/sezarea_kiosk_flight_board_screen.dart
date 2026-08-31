import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../kiosk/sezarea_kiosk_flight_service.dart';

class SezareaKioskFlightBoardScreen extends StatefulWidget {
  const SezareaKioskFlightBoardScreen({
    super.key,
    this.dataSource,
    this.initialAirport = 'PAP',
  });

  final SezareaKioskFlightDataSource? dataSource;
  final String initialAirport;

  @override
  State<SezareaKioskFlightBoardScreen> createState() =>
      _SezareaKioskFlightBoardScreenState();
}

class _SezareaKioskFlightBoardScreenState
    extends State<SezareaKioskFlightBoardScreen> {
  static const _blue = Color(0xFF1595D3);
  static const _darkBlue = Color(0xFF087FC3);
  static const _airports = <String, String>{
    'PAP': 'Port-au-Prince',
    'CAP': 'Cap-Haïtien',
    'CYA': 'Les Cayes',
    'JAK': 'Jacmel',
  };

  late final SezareaKioskFlightDataSource _dataSource;
  final _searchController = TextEditingController();
  Timer? _refreshTimer;
  late String _airport;
  String _mode = 'arrivals';
  DateTime _date = DateTime.now();
  bool _loading = false;
  String? _error;
  String _provider = '';
  bool _usedMockData = false;
  bool _cached = false;
  int _requestSequence = 0;
  DateTime? _updatedAt;
  List<SezareaKioskFlight> _flights = const [];

  @override
  void initState() {
    super.initState();
    _dataSource = widget.dataSource ?? SezareaKioskFlightService();
    _airport = _airports.containsKey(widget.initialAirport)
        ? widget.initialAirport
        : 'PAP';
    unawaited(_loadFlights());
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_loadFlights(silent: true)),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFlights({bool silent = false}) async {
    // A kiosk user can switch airport or direction while an automatic refresh
    // is still in flight. Keep every selection responsive, but only allow the
    // newest request to update the board.
    final requestId = ++_requestSequence;
    final airport = _airport;
    final mode = _mode;
    final date = _date;
    final flightNumber = _searchController.text;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _dataSource.fetchFlights(
        airport: airport,
        mode: mode,
        date: date,
        flightNumber: flightNumber,
      );
      if (!mounted || requestId != _requestSequence) return;
      setState(() {
        _flights = result.flights;
        _provider = result.provider;
        _usedMockData = result.usedMockData;
        _cached = result.cached;
        _updatedAt = DateTime.now();
      });
    } catch (error) {
      if (!mounted || requestId != _requestSequence) return;
      setState(() => _error = '$error');
      if (!silent && _flights.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Les vols n’ont pas pu être actualisés.'),
          ),
        );
      }
    } finally {
      if (mounted && requestId == _requestSequence) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 2)),
      lastDate: DateTime.now().add(const Duration(days: 7)),
      helpText: 'Sélectionner une date de vol',
    );
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
    await _loadFlights();
  }

  void _selectMode(String mode) {
    if (_mode == mode) return;
    setState(() => _mode = mode);
    unawaited(_loadFlights());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        return Column(
          children: [
            _header(compact),
            if (_error != null) _errorStrip(),
            if (_usedMockData) _mockStrip(),
            Expanded(child: _flightTable(constraints.maxWidth)),
            _footer(compact),
          ],
        );
      },
    ),
  );

  Widget _header(bool compact) => Container(
    key: const Key('sezarea-flight-board-hero'),
    height: compact ? 198 : 148,
    padding: EdgeInsets.fromLTRB(
      compact ? 10 : 18,
      compact ? 10 : 12,
      compact ? 10 : 18,
      compact ? 12 : 14,
    ),
    color: _blue,
    child: Column(
      children: [
        Row(
          children: [
            _HeaderAction(
              key: const Key('sezarea-flight-board-back'),
              icon: Icons.arrow_back_rounded,
              tooltip: 'Retour',
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SEZAREA KIOSK · VOLS',
                  style: TextStyle(
                    color: Color(0xFFDDF4FF),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  _mode == 'arrivals' ? 'Arrivées' : 'Départs',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 28 : 34,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            const Spacer(),
            if (!compact)
              Text(
                '${_airports[_airport]} · $_airport',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                ),
              ),
            const SizedBox(width: 12),
            _HeaderAction(
              key: const Key('sezarea-flight-board-refresh'),
              icon: Icons.refresh_rounded,
              tooltip: 'Actualiser',
              onTap: _loading ? null : _loadFlights,
              spinning: _loading,
            ),
          ],
        ),
        SizedBox(height: compact ? 10 : 12),
        if (compact) ...[
          Row(
            children: [
              Expanded(child: _modeSelector()),
              const SizedBox(width: 8),
              Expanded(child: _airportSelector()),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _dateButton(compact: true),
              const SizedBox(width: 8),
              Expanded(child: _searchField()),
            ],
          ),
        ] else
          Row(
            children: [
              SizedBox(width: 290, child: _modeSelector()),
              const SizedBox(width: 12),
              SizedBox(width: 235, child: _airportSelector()),
              const SizedBox(width: 12),
              _dateButton(),
              const SizedBox(width: 12),
              Expanded(child: _searchField()),
            ],
          ),
      ],
    ),
  );

  Widget _modeSelector() => Container(
    height: 46,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0x3300477A),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0x55FFFFFF)),
    ),
    child: Row(
      children: [
        Expanded(
          child: _ModeTab(
            key: const Key('sezarea-flight-arrivals'),
            selected: _mode == 'arrivals',
            icon: Icons.flight_land_rounded,
            label: 'Arrivées',
            onTap: () => _selectMode('arrivals'),
          ),
        ),
        Expanded(
          child: _ModeTab(
            key: const Key('sezarea-flight-departures'),
            selected: _mode == 'departures',
            icon: Icons.flight_takeoff_rounded,
            label: 'Départs',
            onTap: () => _selectMode('departures'),
          ),
        ),
      ],
    ),
  );

  Widget _airportSelector() => Container(
    height: 46,
    padding: const EdgeInsets.symmetric(horizontal: 11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        key: const Key('sezarea-flight-airport'),
        value: _airport,
        isExpanded: true,
        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
        items: _airports.entries
            .map(
              (entry) => DropdownMenuItem(
                value: entry.key,
                child: Text(
                  '${entry.value} (${entry.key})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF164465),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            )
            .toList(growable: false),
        onChanged: (value) {
          if (value == null || value == _airport) return;
          setState(() => _airport = value);
          unawaited(_loadFlights());
        },
      ),
    ),
  );

  Widget _dateButton({bool compact = false}) => SizedBox(
    height: 46,
    child: TextButton.icon(
      key: const Key('sezarea-flight-date'),
      onPressed: _pickDate,
      icon: const Icon(Icons.calendar_month_rounded, size: 19),
      label: Text(compact ? _shortDate(_date) : 'Date · ${_shortDate(_date)}'),
      style: TextButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF164465),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 15),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
  );

  Widget _searchField() => SizedBox(
    height: 46,
    child: TextField(
      key: const Key('sezarea-flight-search'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => unawaited(_loadFlights()),
      decoration: InputDecoration(
        hintText: 'Numéro de vol',
        hintStyle: const TextStyle(color: Color(0xFF6F8A9D)),
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        suffixIcon: IconButton(
          tooltip: 'Rechercher',
          onPressed: _loading ? null : _loadFlights,
          icon: const Icon(Icons.arrow_forward_rounded, size: 20),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  Widget _errorStrip() => _InfoStrip(
    key: const Key('sezarea-flight-error'),
    color: const Color(0xFFC62828),
    icon: Icons.cloud_off_rounded,
    text: 'Service de vols indisponible · $_error',
    action: TextButton(
      onPressed: _loading ? null : _loadFlights,
      style: TextButton.styleFrom(foregroundColor: Colors.white),
      child: const Text('RÉESSAYER'),
    ),
  );

  Widget _mockStrip() => const _InfoStrip(
    key: Key('sezarea-flight-mock-notice'),
    color: Color(0xFFE38B16),
    icon: Icons.science_outlined,
    text:
        'MODE DÉMONSTRATION · Ajoutez une clé de fournisseur Airport Connect pour afficher les vols réels.',
  );

  Widget _flightTable(double viewportWidth) => LayoutBuilder(
    builder: (context, constraints) {
      final tableWidth = math.max(900.0, viewportWidth);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: tableWidth,
          height: constraints.maxHeight,
          child: Column(
            children: [
              _FidsTableHeader(arrivals: _mode == 'arrivals'),
              Expanded(
                child: _loading && _flights.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(color: _blue),
                      )
                    : _flights.isEmpty
                    ? _emptyState()
                    : ListView.builder(
                        key: const Key('sezarea-flight-board-scroll'),
                        padding: EdgeInsets.zero,
                        itemCount: _flights.length,
                        itemExtent: 58,
                        itemBuilder: (context, index) => _FidsFlightRow(
                          flight: _flights[index],
                          arrivals: _mode == 'arrivals',
                          alternate: index.isOdd,
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _emptyState() => Center(
    key: const Key('sezarea-flight-empty'),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.flight_rounded, color: Color(0xFF6C9ABC), size: 46),
        const SizedBox(height: 10),
        const Text(
          'Aucun vol trouvé',
          style: TextStyle(
            color: Color(0xFF174568),
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Vérifiez la date, l’aéroport ou le numéro de vol.',
          style: TextStyle(color: Colors.blueGrey.shade600),
        ),
      ],
    ),
  );

  Widget _footer(bool compact) => Container(
    height: compact ? 46 : 52,
    padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20),
    color: _blue,
    child: Row(
      children: [
        Text(
          _updatedAt == null
              ? 'Connexion Airport Connect…'
              : 'Actualisé ${_clock(_updatedAt!)}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 28),
          Text(
            _longDate(_date),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
        const Spacer(),
        if (_provider.isNotEmpty)
          Text(
            '${_cached ? 'CACHE · ' : ''}${_provider.toUpperCase()}',
            style: const TextStyle(
              color: Color(0xFFD9F3FF),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
            ),
          ),
        if (!compact) ...[
          const SizedBox(width: 20),
          for (var index = 0; index < 14; index++) ...[
            if (index > 0) const SizedBox(width: 10),
            Container(
              width: 6,
              height: 6,
              color: index == 0 ? Colors.white : const Color(0x667CE0FF),
            ),
          ],
        ],
      ],
    ),
  );

  static String _clock(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  static String _shortDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  static String _longDate(DateTime value) {
    const months = <String>[
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre',
    ];
    return '${value.day} ${months[value.month - 1]} ${value.year}';
  }
}

class _FidsTableHeader extends StatelessWidget {
  const _FidsTableHeader({required this.arrivals});

  final bool arrivals;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    color: _SezareaKioskFlightBoardScreenState._darkBlue,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        _FidsCell(flex: 24, text: arrivals ? 'Provenance' : 'Destination'),
        const _FidsCell(flex: 12, text: 'Vol'),
        const _FidsCell(flex: 22, text: 'Compagnie'),
        const _FidsCell(flex: 14, text: 'Heure'),
        const _FidsCell(flex: 16, text: 'Terminal · Porte'),
        const _FidsCell(flex: 12, text: 'Statut', alignRight: true),
      ],
    ),
  );
}

class _FidsFlightRow extends StatelessWidget {
  const _FidsFlightRow({
    required this.flight,
    required this.arrivals,
    required this.alternate,
  });

  final SezareaKioskFlight flight;
  final bool arrivals;
  final bool alternate;

  @override
  Widget build(BuildContext context) {
    final status = _statusStyle(flight.status);
    final scheduled = _flightTime(flight.scheduledTime);
    final actual = _flightTime(flight.actualTime);
    final changed = actual.isNotEmpty && actual != scheduled;
    final time = changed ? actual : scheduled;
    return Container(
      key: ValueKey('sezarea-flight-${flight.flightNumber}'),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: alternate ? const Color(0xFFDDEFF8) : Colors.white,
      child: Row(
        children: [
          _FidsCell(
            flex: 24,
            text: flight.routeAirport,
            textColor: const Color(0xFF203B50),
          ),
          _FidsCell(
            flex: 12,
            text: flight.flightNumber,
            textColor: const Color(0xFF173E5B),
            bold: true,
          ),
          _FidsCell(
            flex: 22,
            text: flight.airline,
            textColor: const Color(0xFF173E5B),
            bold: true,
            leading: Container(
              width: 25,
              height: 25,
              margin: const EdgeInsets.only(right: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF1595D3),
                shape: BoxShape.circle,
              ),
              child: Icon(
                arrivals
                    ? Icons.flight_land_rounded
                    : Icons.flight_takeoff_rounded,
                size: 15,
                color: Colors.white,
              ),
            ),
          ),
          _FidsCell(
            flex: 14,
            text: time.isEmpty ? '—' : time,
            textColor: changed || status.alert
                ? const Color(0xFFE32929)
                : const Color(0xFF203B50),
            bold: changed || status.alert,
          ),
          _FidsCell(
            flex: 16,
            text:
                '${flight.terminal.isEmpty ? '—' : flight.terminal} · ${flight.gate.isEmpty ? '—' : flight.gate}',
            textColor: const Color(0xFF203B50),
          ),
          _FidsCell(
            flex: 12,
            text: status.label,
            textColor: status.color,
            bold: status.alert,
            alignRight: true,
          ),
        ],
      ),
    );
  }

  static String _flightTime(String raw) {
    if (raw.trim().isEmpty) return '';
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed != null) {
      return '${parsed.hour.toString().padLeft(2, '0')}:'
          '${parsed.minute.toString().padLeft(2, '0')}';
    }
    final match = RegExp(r'(\d{2}):(\d{2})').firstMatch(raw);
    return match == null ? raw : '${match.group(1)}:${match.group(2)}';
  }

  static _FidsStatus _statusStyle(String value) {
    switch (value.toLowerCase()) {
      case 'landed':
        return const _FidsStatus('Atterri', Color(0xFF087443));
      case 'boarding':
        return const _FidsStatus('Embarquement', Color(0xFF1255A5));
      case 'departed':
        return const _FidsStatus('Parti', Color(0xFF5A3FC0));
      case 'delayed':
        return const _FidsStatus('Retardé', Color(0xFFE32929), alert: true);
      case 'cancelled':
        return const _FidsStatus('Annulé', Color(0xFFE32929), alert: true);
      default:
        return const _FidsStatus('À l’heure', Color(0xFF203B50));
    }
  }
}

class _FidsCell extends StatelessWidget {
  const _FidsCell({
    required this.flex,
    required this.text,
    this.textColor = Colors.white,
    this.bold = false,
    this.alignRight = false,
    this.leading,
  });

  final int flex;
  final String text;
  final Color textColor;
  final bool bold;
  final bool alignRight;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Expanded(
    flex: flex,
    child: Row(
      mainAxisAlignment: alignRight
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: [
        if (leading != null) leading!,
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: alignRight ? TextAlign.right : TextAlign.left,
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    super.key,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? Colors.white : Colors.transparent,
    borderRadius: BorderRadius.circular(5),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 18,
            color: selected ? const Color(0xFF087FC3) : Colors.white,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? const Color(0xFF087FC3) : Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.spinning = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool spinning;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: const Color(0x2EFFFFFF),
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: SizedBox(
          width: 42,
          height: 42,
          child: spinning
              ? const Padding(
                  padding: EdgeInsets.all(11),
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Icon(icon, color: Colors.white),
        ),
      ),
    ),
  );
}

class _InfoStrip extends StatelessWidget {
  const _InfoStrip({
    super.key,
    required this.color,
    required this.icon,
    required this.text,
    this.action,
  });

  final Color color;
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    height: 42,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    color: color,
    child: Row(
      children: [
        Icon(icon, color: Colors.white, size: 20),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (action != null) action!,
      ],
    ),
  );
}

class _FidsStatus {
  const _FidsStatus(this.label, this.color, {this.alert = false});

  final String label;
  final Color color;
  final bool alert;
}
