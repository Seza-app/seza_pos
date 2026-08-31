part of 'app_modules.dart';

const String _sezaEsimApiBase = String.fromEnvironment(
  'SEZA_KIOSK_ESIM_API_BASE_URL',
  defaultValue: SezaBackendConfig.apiBase,
);

enum _EsimFlowStep { countries, packageDetails, orderDetails }

enum _EsimPackageSegment { standard, unlimited }

enum _EsimPaymentMethod { cash, card }

enum _EsimCardPaymentPath { tapOnPos, qrCheckout }

class SezaEsimAiraloScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final double? walletBalanceHTG;

  const SezaEsimAiraloScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.walletBalanceHTG,
  });

  @override
  State<SezaEsimAiraloScreen> createState() => _SezaEsimAiraloScreenState();
}

class _SezaEsimAiraloScreenState extends State<SezaEsimAiraloScreen>
    with SingleTickerProviderStateMixin {
  static const Color bg = Color(0xFFF4EFE6);
  static const Color card = Color(0xFFF9F9F9);
  static const Color panel = Color(0xFFF0ECE6);
  static const Color fieldBg = Color(0xFFFFFAF2);
  static const Color stroke = Color(0xFFE2DDD4);
  static const Color ink = Color(0xFF111111);
  static const Color muted = Color(0xFF5A5A5A);
  static const Color muted2 = Color(0xFF7C7C7C);
  static const Color primary = Color(0xFF334155);
  static const Color accent = Color(0xFFF68B2E);
  static const String _historyPrefsKey = 'esim_history_v1';

  static const List<String> _popularCountries = <String>[
    'US',
    'JP',
    'FR',
    'GB',
    'CA',
    'HT',
    'DO',
  ];

  static const Map<String, String> _countryAliases = <String, String>{
    'us': 'US',
    'usa': 'US',
    'unitedstates': 'US',
    'united states': 'US',
    'jp': 'JP',
    'japan': 'JP',
    'fr': 'FR',
    'france': 'FR',
    'gb': 'GB',
    'uk': 'GB',
    'unitedkingdom': 'GB',
    'united kingdom': 'GB',
    'ca': 'CA',
    'canada': 'CA',
    'ht': 'HT',
    'haiti': 'HT',
    'do': 'DO',
    'dominicanrepublic': 'DO',
    'dominican republic': 'DO',
    'mx': 'MX',
    'mexico': 'MX',
    'br': 'BR',
    'brazil': 'BR',
    'es': 'ES',
    'spain': 'ES',
    'de': 'DE',
    'germany': 'DE',
    'it': 'IT',
    'italy': 'IT',
  };

  static const Map<String, String> _fallbackCountryNames = <String, String>{
    'US': 'United States',
    'JP': 'Japan',
    'FR': 'France',
    'GB': 'United Kingdom',
    'CA': 'Canada',
    'HT': 'Haiti',
    'DO': 'Dominican Republic',
    'MX': 'Mexico',
    'BR': 'Brazil',
    'ES': 'Spain',
    'DE': 'Germany',
    'IT': 'Italy',
  };

  static const Set<String> _stripeZeroDecimalCurrencies = <String>{
    'bif',
    'clp',
    'djf',
    'gnf',
    'jpy',
    'kmf',
    'krw',
    'mga',
    'pyg',
    'rwf',
    'ugx',
    'vnd',
    'vuv',
    'xaf',
    'xof',
    'xpf',
  };

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _ccEmailController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  _EsimFlowStep _flowStep = _EsimFlowStep.countries;
  _EsimPackageSegment _packageSegment = _EsimPackageSegment.standard;
  _EsimPaymentMethod _preferredPaymentMethod = _EsimPaymentMethod.card;
  String _selectedCountry = 'US';
  _AiraloStorePackage? _selectedPackage;
  int _orderQuantity = 1;
  bool _loadingCountries = false;
  bool _loadingConfig = false;
  bool _loadingPackages = false;
  bool _hasRequestedPackages = false;
  bool _paymentFlowBusy = false;
  bool _loadingInstructions = false;
  String? _orderingPackageId;
  String? _error;
  String? _hint;
  String _instructionLang = 'en';
  List<_AiraloCountryOption> _countries = const <_AiraloCountryOption>[];
  List<_AiraloStorePackage> _packages = const <_AiraloStorePackage>[];
  _AiraloOrderSummary? _lastOrder;
  Map<String, dynamic>? _lastInstructions;
  final List<_EsimOrderHistoryItem> _orderHistory = <_EsimOrderHistoryItem>[];
  late final AnimationController _posPulseController;
  late final Animation<double> _travelBadgeScale;
  late final Animation<double> _travelIconShift;
  late final Animation<double> _travelIconTilt;
  bool _headerAnimatedIn = false;

  @override
  void initState() {
    super.initState();
    _posPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _travelBadgeScale = Tween<double>(begin: 1.0, end: 1.03).animate(
      CurvedAnimation(parent: _posPulseController, curve: Curves.easeInOut),
    );
    _travelIconShift = Tween<double>(begin: -2.0, end: 3.0).animate(
      CurvedAnimation(parent: _posPulseController, curve: Curves.easeInOut),
    );
    _travelIconTilt = Tween<double>(begin: -0.09, end: 0.09).animate(
      CurvedAnimation(parent: _posPulseController, curve: Curves.easeInOut),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _headerAnimatedIn = true);
    });
    unawaited(_loadPersistedHistory());
    _loadBackendConfig();
    _loadCountries();
  }

  @override
  void dispose() {
    _posPulseController.dispose();
    _searchController.dispose();
    _emailController.dispose();
    _ccEmailController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Uri _apiUri(String path, [Map<String, String>? query]) {
    final base = _sezaEsimApiBase.endsWith('/')
        ? _sezaEsimApiBase.substring(0, _sezaEsimApiBase.length - 1)
        : _sezaEsimApiBase;
    final uri = Uri.parse('$base$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return <String, dynamic>{
        'ok': false,
        'error': 'Unexpected JSON payload.',
      };
    } catch (_) {
      final preview = resp.body.length > 180
          ? resp.body.substring(0, 180)
          : resp.body;
      return <String, dynamic>{
        'ok': false,
        'error': 'Invalid JSON (HTTP ${resp.statusCode}): $preview',
      };
    }
  }

  String _extractError(Map<String, dynamic> data, int statusCode) {
    final primaryMsg = _esimPickString(data, const <String>[
      'error',
      'message',
      'detail',
    ]);
    if (primaryMsg != null && primaryMsg.isNotEmpty) return primaryMsg;

    final errors = data['errors'];
    if (errors is List && errors.isNotEmpty) {
      final first = _esimAsMap(errors[0]);
      final nested = _esimPickString(first, const <String>[
        'message',
        'title',
        'detail',
      ]);
      if (nested != null && nested.isNotEmpty) return nested;
    }
    return 'Request failed (HTTP $statusCode).';
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _error = message);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showHint(String message) {
    if (!mounted) return;
    setState(() => _hint = message);
  }

  String _flowLabel(_EsimFlowStep step) {
    switch (step) {
      case _EsimFlowStep.countries:
        return 'Countries';
      case _EsimFlowStep.packageDetails:
        return 'Package';
      case _EsimFlowStep.orderDetails:
        return 'Order';
    }
  }

  String _countryNameForCode(String rawCode) {
    final cc = rawCode.trim().toUpperCase();
    if (cc.isEmpty) return rawCode;
    final found = _countries.where((c) => c.code == cc).toList();
    if (found.isNotEmpty) return found[0].name;
    return _fallbackCountryNames[cc] ?? cc;
  }

  String? _resolveCountryCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final compact = trimmed.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (compact.length == 2) return compact.toUpperCase();
    final fromRaw = _countryAliases[trimmed.toLowerCase()];
    if (fromRaw != null) return fromRaw;
    final fromCompact = _countryAliases[compact];
    if (fromCompact != null) return fromCompact;
    return null;
  }

  bool _looksLikeEmail(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return false;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);
  }

  String _paymentMethodLabel(_EsimPaymentMethod method) {
    switch (method) {
      case _EsimPaymentMethod.cash:
        return 'Cash';
      case _EsimPaymentMethod.card:
        return 'Card';
    }
  }

  String _paymentMethodValue(_EsimPaymentMethod method) {
    switch (method) {
      case _EsimPaymentMethod.cash:
        return 'cash';
      case _EsimPaymentMethod.card:
        return 'card';
    }
  }

  Color _statusColor(String? raw) {
    final status = (raw ?? '').trim().toLowerCase();
    if (status == 'active' || status == 'completed' || status == 'succeeded') {
      return const Color(0xFF166534);
    }
    if (status == 'pending' || status == 'processing') {
      return const Color(0xFF9A3412);
    }
    if (status == 'failed' || status == 'canceled') {
      return const Color(0xFF991B1B);
    }
    return const Color(0xFF334155);
  }

  Widget _statusBadge(String status) {
    final tone = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Text(
        status.trim().isEmpty ? 'n/a' : status.trim(),
        style: TextStyle(
          color: tone,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    );
  }

  String _historyTimeLabel(DateTime when) {
    final mm = when.month.toString().padLeft(2, '0');
    final dd = when.day.toString().padLeft(2, '0');
    final hh = when.hour.toString().padLeft(2, '0');
    final min = when.minute.toString().padLeft(2, '0');
    return '$mm/$dd ${when.year} • $hh:$min';
  }

  Future<void> _persistHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = _orderHistory
          .take(30)
          .map((item) => item.toJson())
          .toList(growable: false);
      await prefs.setString(_historyPrefsKey, jsonEncode(payload));
    } catch (_) {
      // Keep UX resilient even if persistence fails.
    }
  }

  Future<void> _loadPersistedHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyPrefsKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      final rows = _esimAsList(decoded);
      final restored = rows
          .map(
            (row) => _EsimOrderHistoryItem.fromJson(
              _esimAsMap(row) ?? const <String, dynamic>{},
            ),
          )
          .where((item) => item.order.id.trim().isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _orderHistory
          ..clear()
          ..addAll(restored.take(30));
      });
    } catch (_) {
      // Ignore malformed history and keep app usable.
    }
  }

  Future<bool> _runTimedPaymentStep({
    required String title,
    required String progressLabel,
    required String doneLabel,
    required IconData doneIcon,
  }) async {
    if (!mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TimedProgressConfirmDialog(
        title: title,
        progressLabel: progressLabel,
        doneLabel: doneLabel,
        doneIcon: doneIcon,
        actionLabel: 'Complete Sale',
      ),
    );
    return result == true;
  }

  Future<bool> _runStripePayment(_AiraloStorePackage pkg) async {
    try {
      final resp = await http
          .post(
            _apiUri('/api/esim/airalo/stripe/checkout-session'),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              'packageId': pkg.id,
              'quantity': _orderQuantity,
              'amount': pkg.price == null
                  ? null
                  : (pkg.price! * _orderQuantity),
              'currency': (pkg.currency ?? 'USD').trim().toUpperCase(),
              'email': _emailController.text.trim(),
              'packageName': _packageListTitle(pkg),
              'countryCode': pkg.countryCode.trim().toUpperCase(),
            }),
          )
          .timeout(const Duration(seconds: 35));
      final data = await _readJson(resp);
      if (resp.statusCode < 200 ||
          resp.statusCode >= 300 ||
          data['ok'] == false) {
        _showError(_extractError(data, resp.statusCode));
        return false;
      }
      final payload = _esimAsMap(data['data']) ?? data;
      final sessionId = _esimPickString(payload, const <String>[
        'sessionId',
        'session_id',
        'id',
      ]);
      final checkoutUrl = _esimPickString(payload, const <String>[
        'checkoutUrl',
        'checkout_url',
        'url',
        'session_url',
      ]);
      if (sessionId == null || sessionId.trim().isEmpty) {
        _showError('Stripe session ID missing from backend response.');
        return false;
      }
      if (checkoutUrl == null || checkoutUrl.trim().isEmpty) {
        _showError('Stripe session URL missing from backend response.');
        return false;
      }

      final paid = await _showStripeCheckoutQrAndWait(
        sessionId: sessionId.trim(),
        checkoutUrl: checkoutUrl.trim(),
      );
      if (!paid) {
        _showHint(
          'Stripe checkout still pending. Ask customer to complete payment.',
        );
      }
      return paid;
    } on _EsimApiException catch (e) {
      _showError(e.message);
      return false;
    } catch (_) {
      _showError('Unable to start Stripe payment right now.');
      return false;
    }
  }

  Future<bool> _showStripeCheckoutQrAndWait({
    required String sessionId,
    required String checkoutUrl,
  }) async {
    if (!mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _StripeCheckoutQrDialog(
        checkoutUrl: checkoutUrl,
        onOpenLink: () => _openExternalUrl(checkoutUrl),
        waitForPayment: () =>
            _waitForStripeCheckoutCompletion(sessionId, maxAttempts: 90),
      ),
    );
    return result == true;
  }

  Future<bool> _waitForStripeCheckoutCompletion(
    String sessionId, {
    int maxAttempts = 15,
  }) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final resp = await http
          .get(
            _apiUri(
              '/api/esim/airalo/stripe/checkout-session/${Uri.encodeComponent(sessionId)}',
            ),
            headers: const <String, String>{'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 20));
      final data = await _readJson(resp);
      if (resp.statusCode < 200 ||
          resp.statusCode >= 300 ||
          data['ok'] == false) {
        throw _EsimApiException(_extractError(data, resp.statusCode));
      }
      final payload = _esimAsMap(data['data']) ?? data;
      final isPaid = payload['isPaid'] == true;
      final status = (_esimPickString(payload, const <String>['status']) ?? '')
          .toLowerCase();
      final paymentStatus =
          (_esimPickString(payload, const <String>[
                    'paymentStatus',
                    'payment_status',
                  ]) ??
                  '')
              .toLowerCase();
      if (isPaid || paymentStatus == 'paid' || status == 'complete') {
        return true;
      }
      if (status == 'expired') return false;
      if (attempt < maxAttempts - 1) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    return false;
  }

  String _stripeCurrencyForOrder(_AiraloStorePackage pkg) {
    final cc = (pkg.currency ?? 'USD').trim().toLowerCase();
    return cc.isEmpty ? 'usd' : cc;
  }

  int? _stripeAmountMinorForOrder(_AiraloStorePackage pkg) {
    if (pkg.price == null) return null;
    final amountMajor = pkg.price! * _orderQuantity;
    if (!(amountMajor > 0)) return null;
    final currency = _stripeCurrencyForOrder(pkg);
    if (_stripeZeroDecimalCurrencies.contains(currency)) {
      return amountMajor.round();
    }
    return (amountMajor * 100).round();
  }

  Future<String> _fetchTapToPayConnectionToken() async {
    final resp = await http
        .post(
          _apiUri('/api/esim/airalo/stripe/terminal/connection-token'),
          headers: const <String, String>{'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 25));
    final data = await _readJson(resp);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _EsimApiException(_extractError(data, resp.statusCode));
    }
    final payload = _esimAsMap(data['data']) ?? data;
    final secret = _esimPickString(payload, const <String>[
      'secret',
      'connectionToken',
      'connection_token',
      'token',
    ]);
    if (secret == null || secret.trim().isEmpty) {
      throw const _EsimApiException(
        'Stripe connection token missing from backend response.',
      );
    }
    return secret.trim();
  }

  Future<void> _ensureTapToPayPermissions() async {
    final statuses = await <Permission>[
      Permission.locationWhenInUse,
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
    final denied = statuses.values.any((status) => !status.isGranted);
    if (denied) {
      throw const _EsimApiException(
        'Tap to Pay requires Location and Bluetooth permissions on this POS.',
      );
    }
  }

  Future<void> _ensureTapToPayTerminalInitialized() async {
    if (stripe_terminal.Terminal.isInitialized) return;
    await stripe_terminal.Terminal.initTerminal(
      shouldPrintLogs: kDebugMode,
      fetchToken: _fetchTapToPayConnectionToken,
    );
  }

  Future<stripe_terminal.Location?> _pickStripeLocation(
    List<stripe_terminal.Location> locations,
  ) async {
    if (locations.isEmpty || !mounted) return null;
    if (locations.length == 1) return locations[0];
    return showModalBottomSheet<stripe_terminal.Location>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        String title(stripe_terminal.Location location) {
          final name = (location.displayName ?? '').trim();
          if (name.isNotEmpty) return name;
          final id = (location.id ?? '').trim();
          if (id.isNotEmpty) return id;
          return 'Stripe Location';
        }

        String subtitle(stripe_terminal.Location location) {
          final city = (location.address?.city ?? '').trim();
          final country = (location.address?.country ?? '').trim();
          final parts = <String>[
            if (city.isNotEmpty) city,
            if (country.isNotEmpty) country.toUpperCase(),
          ];
          if (parts.isEmpty) {
            return (location.id ?? '').trim();
          }
          return parts.join(', ');
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Stripe Location',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 10),
                for (final location in locations) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(location),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF6EB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF4BD7A)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.store_rounded,
                            color: Color(0xFF0F766E),
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title(location),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle(location),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: muted2,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (location != locations.last) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isTapToPayUnsupportedCode(stripe_terminal.TerminalExceptionCode code) {
    switch (code) {
      case stripe_terminal.TerminalExceptionCode.tapToPayUnsupportedDevice:
      case stripe_terminal
          .TerminalExceptionCode
          .tapToPayUnsupportedOperatingSystemVersion:
      case stripe_terminal.TerminalExceptionCode.tapToPayUnsupportedProcessor:
      case stripe_terminal.TerminalExceptionCode.nfcDisabled:
      case stripe_terminal
          .TerminalExceptionCode
          .unsupportedMobileDeviceConfiguration:
      case stripe_terminal.TerminalExceptionCode.tapToPayDeviceTampered:
      case stripe_terminal.TerminalExceptionCode.tapToPayInsecureEnvironment:
      case stripe_terminal.TerminalExceptionCode.tapToPayDebugNotSupported:
        return true;
      default:
        return false;
    }
  }

  String _tapToPayErrorMessage(stripe_terminal.TerminalException err) {
    if (err.code ==
        stripe_terminal.TerminalExceptionCode.tapToPayDebugNotSupported) {
      return 'Tap to Pay on Android is blocked in debug builds. Run a release build on this POS.';
    }
    if (err.code ==
        stripe_terminal.TerminalExceptionCode.featureNotEnabledOnAccount) {
      return 'Tap to Pay is not enabled on this Stripe account yet.';
    }
    if (_isTapToPayUnsupportedCode(err.code)) {
      return 'This POS does not meet Stripe Tap to Pay requirements for on-device card taps.';
    }
    if (err.message.trim().isNotEmpty) return err.message.trim();
    return 'Tap-to-pay failed on this POS. Try again.';
  }

  Future<bool> _runTapToPayOnPosPayment(_AiraloStorePackage pkg) async {
    try {
      await _ensureTapToPayPermissions();
      await _ensureTapToPayTerminalInitialized();
      final terminal = stripe_terminal.Terminal.instance;

      final supportsTapToPay = await terminal.supportsReadersOfType(
        discoveryConfiguration:
            const stripe_terminal.TapToPayDiscoveryConfiguration(
              isSimulated: false,
            ),
      );
      if (!supportsTapToPay) {
        throw const _EsimApiException(
          'This POS does not support Tap to Pay on Android.',
        );
      }

      final amountMinor = _stripeAmountMinorForOrder(pkg);
      if (amountMinor == null || amountMinor <= 0) {
        throw const _EsimApiException('Tap-to-pay amount is invalid.');
      }

      stripe_terminal.Reader? connectedReader = await terminal
          .getConnectedReader();
      if (connectedReader?.deviceType != stripe_terminal.DeviceType.tapToPay) {
        if (connectedReader != null) {
          await terminal.disconnectReader();
          connectedReader = null;
        }

        final locations = (await terminal.listLocations(
          limit: 20,
        )).where((loc) => (loc.id ?? '').trim().isNotEmpty).toList();
        if (locations.isEmpty) {
          throw const _EsimApiException(
            'No Stripe Terminal location found. Create one in Stripe dashboard first.',
          );
        }
        final selectedLocation = await _pickStripeLocation(locations);
        if (selectedLocation == null) return false;
        final locationId = (selectedLocation.id ?? '').trim();
        if (locationId.isEmpty) {
          throw const _EsimApiException('Selected Stripe location is invalid.');
        }

        final discoveredReaderEvents = await terminal
            .discoverReaders(
              const stripe_terminal.TapToPayDiscoveryConfiguration(
                isSimulated: false,
              ),
            )
            .take(1)
            .toList()
            .timeout(const Duration(seconds: 35));
        final discoveredReaders = discoveredReaderEvents.isEmpty
            ? const <stripe_terminal.Reader>[]
            : discoveredReaderEvents[0];
        if (discoveredReaders.isEmpty) {
          throw const _EsimApiException(
            'No Tap-to-Pay reader discovered on this POS.',
          );
        }

        connectedReader = await terminal.connectReader(
          discoveredReaders[0],
          configuration: stripe_terminal.TapToPayConnectionConfiguration(
            locationId: locationId,
            readerDelegate: null,
          ),
        );
      }

      _showHint(
        'Tap ready on "${connectedReader?.label ?? connectedReader?.serialNumber ?? 'this POS'}". Ask customer to tap card now.',
      );

      final createdIntent = await terminal.createPaymentIntent(
        stripe_terminal.PaymentIntentParameters(
          amount: amountMinor,
          currency: _stripeCurrencyForOrder(pkg),
          captureMethod: stripe_terminal.CaptureMethod.automatic,
          metadata: <String, String>{
            'source': 'seza_pos_esim_taptopay',
            'packageId': pkg.id,
            'quantity': '$_orderQuantity',
            'countryCode': pkg.countryCode.trim().toUpperCase(),
          },
          description: _packageListTitle(pkg),
          receiptEmail: _emailController.text.trim().isEmpty
              ? null
              : _emailController.text.trim(),
        ),
      );

      final collectedIntent = await terminal.collectPaymentMethod(
        createdIntent,
        customerCancellationEnabled: true,
      );
      final confirmedIntent = await terminal.confirmPaymentIntent(
        collectedIntent,
      );
      switch (confirmedIntent.status) {
        case stripe_terminal.PaymentIntentStatus.succeeded:
        case stripe_terminal.PaymentIntentStatus.processing:
        case stripe_terminal.PaymentIntentStatus.requiresCapture:
          return true;
        case stripe_terminal.PaymentIntentStatus.canceled:
        case stripe_terminal.PaymentIntentStatus.requiresPaymentMethod:
        case stripe_terminal.PaymentIntentStatus.requiresAction:
        case stripe_terminal.PaymentIntentStatus.requiresConfirmation:
          return false;
      }
    } on TimeoutException {
      throw const _EsimApiException(
        'Timed out while discovering Tap-to-Pay reader on this POS.',
      );
    } on stripe_terminal.TerminalException catch (err) {
      if (err.code == stripe_terminal.TerminalExceptionCode.canceled) {
        return false;
      }
      throw _EsimApiException(_tapToPayErrorMessage(err));
    }
  }

  Future<List<_StripeTerminalReader>> _fetchStripeTerminalReaders() async {
    final resp = await http
        .get(
          _apiUri(
            '/api/esim/airalo/stripe/terminal/readers',
            const <String, String>{'limit': '50'},
          ),
          headers: const <String, String>{'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 25));
    final data = await _readJson(resp);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _EsimApiException(_extractError(data, resp.statusCode));
    }
    final rows = _esimAsList((data['data']));
    return rows
        .map(
          (row) => _StripeTerminalReader.fromJson(
            _esimAsMap(row) ?? const <String, dynamic>{},
          ),
        )
        .where((row) => row.id.trim().isNotEmpty)
        .toList();
  }

  Future<_StripeTerminalReader?> _pickStripeTerminalReader(
    List<_StripeTerminalReader> readers,
  ) async {
    if (!mounted) return null;
    if (readers.length == 1) return readers[0];
    return showModalBottomSheet<_StripeTerminalReader>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose POS Reader',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 10),
                for (final reader in readers) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(reader),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF6EB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF4BD7A)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.point_of_sale_rounded,
                            color: Color(0xFF0F766E),
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  reader.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  reader.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: muted2,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (reader != readers.last) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<String> _createTerminalPaymentIntent(_AiraloStorePackage pkg) async {
    final resp = await http
        .post(
          _apiUri('/api/esim/airalo/stripe/terminal/payment-intent'),
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'packageId': pkg.id,
            'quantity': _orderQuantity,
            'amount': pkg.price == null ? null : (pkg.price! * _orderQuantity),
            'currency': (pkg.currency ?? 'USD').trim().toUpperCase(),
            'countryCode': pkg.countryCode.trim().toUpperCase(),
          }),
        )
        .timeout(const Duration(seconds: 30));
    final data = await _readJson(resp);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _EsimApiException(_extractError(data, resp.statusCode));
    }
    final payload = _esimAsMap(data['data']) ?? data;
    final paymentIntentId = _esimPickString(payload, const <String>[
      'paymentIntentId',
      'payment_intent_id',
      'id',
    ]);
    if (paymentIntentId == null || paymentIntentId.trim().isEmpty) {
      throw const _EsimApiException(
        'Stripe Terminal payment intent ID missing.',
      );
    }
    return paymentIntentId.trim();
  }

  Future<void> _processReaderPayment({
    required String readerId,
    required String paymentIntentId,
  }) async {
    if (!await requireSezaOsPaymentReady(context)) {
      throw const _EsimApiException('Merchant readiness blocked this payment.');
    }
    if (!mounted) return;
    final resp = await http
        .post(
          _apiUri('/api/esim/airalo/stripe/terminal/process-payment'),
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'readerId': readerId,
            'paymentIntentId': paymentIntentId,
          }),
        )
        .timeout(const Duration(seconds: 30));
    final data = await _readJson(resp);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _EsimApiException(_extractError(data, resp.statusCode));
    }
  }

  Future<void> _cancelReaderAction(String readerId) async {
    try {
      await http
          .post(
            _apiUri('/api/esim/airalo/stripe/terminal/cancel-action'),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{'readerId': readerId}),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      // Cancellation failure should not block the UI.
    }
  }

  Future<bool> _waitForTerminalPaymentCompletion(String paymentIntentId) async {
    for (var attempt = 0; attempt < 45; attempt++) {
      final resp = await http
          .get(
            _apiUri(
              '/api/esim/airalo/stripe/terminal/payment-intent/${Uri.encodeComponent(paymentIntentId)}',
            ),
            headers: const <String, String>{'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 20));
      final data = await _readJson(resp);
      if (resp.statusCode < 200 ||
          resp.statusCode >= 300 ||
          data['ok'] == false) {
        throw _EsimApiException(_extractError(data, resp.statusCode));
      }
      final payload = _esimAsMap(data['data']) ?? data;
      final status = (_esimPickString(payload, const <String>['status']) ?? '')
          .toLowerCase();
      if (status == 'succeeded' || status == 'requires_capture') return true;
      if (status == 'canceled' || status == 'requires_payment_method') {
        return false;
      }
      if (attempt < 44) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    return false;
  }

  Future<bool> _runTapToPayViaStripeReaderPayment(
    _AiraloStorePackage pkg, {
    bool silentFailure = false,
  }) async {
    try {
      final readers = await _fetchStripeTerminalReaders();
      if (readers.isEmpty) {
        if (!silentFailure) {
          _showError(
            'No Stripe POS readers found. Connect/register a reader in your Stripe account first.',
          );
        }
        return false;
      }
      final reader = await _pickStripeTerminalReader(readers);
      if (reader == null) return false;

      final paymentIntentId = await _createTerminalPaymentIntent(pkg);
      await _processReaderPayment(
        readerId: reader.id,
        paymentIntentId: paymentIntentId,
      );
      _showHint(
        'Reader "${reader.title}" is waiting for card tap/insert. Confirming payment...',
      );

      final paid = await _waitForTerminalPaymentCompletion(paymentIntentId);
      if (!paid) {
        _showHint('Tap-to-pay not completed yet.');
        await _cancelReaderAction(reader.id);
      }
      return paid;
    } on _EsimApiException catch (e) {
      if (!silentFailure) _showError(e.message);
      return false;
    } catch (_) {
      if (!silentFailure) {
        _showError('Unable to process Stripe reader tap-to-pay right now.');
      }
      return false;
    }
  }

  Future<_EsimCardPaymentPath?> _pickCardPaymentPath() async {
    if (!mounted) return null;
    return showModalBottomSheet<_EsimCardPaymentPath>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        Widget paymentPathTile({
          required String index,
          required String title,
          required String subtitle,
          required IconData icon,
          required Color iconColor,
          required _EsimCardPaymentPath path,
        }) {
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).pop(path),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6EB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF4BD7A)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      index,
                      style: const TextStyle(
                        color: Color(0xFF0C4A6E),
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(icon, color: iconColor, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: muted2,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Card Payment',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Both methods are available in parallel.',
                  style: TextStyle(
                    color: muted2,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                paymentPathTile(
                  index: '1',
                  title: 'Tap on POS',
                  subtitle: 'Best when traveler has no internet',
                  icon: Icons.nfc_rounded,
                  iconColor: const Color(0xFF0F766E),
                  path: _EsimCardPaymentPath.tapOnPos,
                ),
                const SizedBox(height: 8),
                paymentPathTile(
                  index: '2',
                  title: 'QR Checkout / Apple Pay',
                  subtitle: 'Customer scans and pays on phone',
                  icon: Icons.qr_code_2_rounded,
                  iconColor: const Color(0xFF1D4ED8),
                  path: _EsimCardPaymentPath.qrCheckout,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _runPosTapWithReaderFallback(_AiraloStorePackage pkg) async {
    try {
      final onPosPaid = await _runTapToPayOnPosPayment(pkg);
      if (onPosPaid) return true;
    } on _EsimApiException {
      // Fall through to Stripe reader fallback.
    } catch (_) {
      // Fall through to Stripe reader fallback.
    }
    return _runTapToPayViaStripeReaderPayment(pkg, silentFailure: true);
  }

  Future<bool> _runCardPayment(_AiraloStorePackage pkg) async {
    _showHint('Starting card payment...');
    final path = await _pickCardPaymentPath();
    if (path == null) return false;

    if (path == _EsimCardPaymentPath.tapOnPos) {
      final posPaid = await _runPosTapWithReaderFallback(pkg);
      if (posPaid) return true;
      _showHint('Tap unavailable. Opening QR checkout...');
      final checkoutPaid = await _runStripePayment(pkg);
      if (!checkoutPaid) _showHint('Payment was not completed.');
      return checkoutPaid;
    }

    final checkoutPaid = await _runStripePayment(pkg);
    if (checkoutPaid) return true;
    _showHint('QR payment not completed. Trying Tap on POS...');
    final posPaid = await _runPosTapWithReaderFallback(pkg);
    if (!posPaid) _showHint('Payment was not completed.');
    return posPaid;
  }

  List<_AiraloCountryOption> _fallbackCountries() {
    final codes = <String>{
      ..._popularCountries.map((e) => e.trim().toUpperCase()),
      ..._countryAliases.values.map((e) => e.trim().toUpperCase()),
    };
    final list = codes
        .where((cc) => cc.isNotEmpty)
        .map(
          (cc) => _AiraloCountryOption(
            code: cc,
            name: _fallbackCountryNames[cc] ?? cc,
          ),
        )
        .toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  List<_AiraloCountryOption> _parseCountries(Map<String, dynamic> root) {
    final out = <_AiraloCountryOption>[];
    for (final row in _esimAsList(root['data'])) {
      final item = _esimFlatten(_esimAsMap(row) ?? const <String, dynamic>{});
      final code = _esimPickString(item, const <String>[
        'code',
        'country_code',
        'iso2',
        'iso',
        'slug',
      ]);
      final name = _esimPickString(item, const <String>[
        'name',
        'title',
        'country',
        'country_name',
      ]);
      if (code == null || code.trim().isEmpty) continue;
      final normalizedCode = code.trim().toUpperCase();
      out.add(
        _AiraloCountryOption(
          code: normalizedCode,
          name: (name == null || name.trim().isEmpty)
              ? (_fallbackCountryNames[normalizedCode] ?? normalizedCode)
              : name.trim(),
        ),
      );
    }
    final byCode = <String, _AiraloCountryOption>{};
    for (final c in out) {
      byCode[c.code] = c;
    }
    final list = byCode.values.toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Future<void> _loadCountries() async {
    if (_loadingCountries) return;
    setState(() {
      _loadingCountries = true;
      _error = null;
      _hint = null;
    });

    try {
      final resp = await http
          .get(
            _apiUri('/api/esim/airalo/countries', const <String, String>{
              'limit': '500',
            }),
          )
          .timeout(const Duration(seconds: 35));
      final data = await _readJson(resp);
      if (resp.statusCode < 200 ||
          resp.statusCode >= 300 ||
          data['ok'] == false) {
        throw _EsimApiException(_extractError(data, resp.statusCode));
      }

      final parsed = _parseCountries(data);
      if (!mounted) return;
      setState(() {
        _countries = parsed.isEmpty ? _fallbackCountries() : parsed;
        if (!_countries.any((c) => c.code == _selectedCountry)) {
          _selectedCountry = _countries.isEmpty ? 'US' : _countries[0].code;
        }
      });
    } on _EsimApiException catch (_) {
      if (!mounted) return;
      setState(() {
        _countries = _fallbackCountries();
        _hint = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _countries = _fallbackCountries();
        _hint = null;
      });
    } finally {
      if (mounted) setState(() => _loadingCountries = false);
    }
  }

  List<_AiraloCountryOption> get _visibleCountries {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _countries;
    final resolvedCode = _resolveCountryCode(query);
    return _countries.where((country) {
      if (resolvedCode != null && country.code == resolvedCode) return true;
      return country.code.toLowerCase().contains(query) ||
          country.name.toLowerCase().contains(query);
    }).toList();
  }

  bool _packageMatchesSegment(_AiraloStorePackage pkg) {
    if (_packageSegment == _EsimPackageSegment.unlimited) {
      return pkg.isUnlimited;
    }
    return !pkg.isUnlimited;
  }

  List<_AiraloStorePackage> get _visiblePackagesBySegment {
    return _packages.where(_packageMatchesSegment).toList();
  }

  String _packageListTitle(_AiraloStorePackage pkg) {
    final days = (pkg.validityDays != null && pkg.validityDays! > 0)
        ? '${pkg.validityDays} days'
        : (pkg.isUnlimited ? 'Unlimited' : pkg.validityLabel);
    final data = pkg.dataLabel;
    if (data == 'Data n/a') return days;
    return '$data - $days';
  }

  Future<void> _selectCountry(_AiraloCountryOption country) async {
    setState(() {
      _selectedCountry = country.code;
      _packageSegment = _EsimPackageSegment.standard;
      _selectedPackage = null;
      _packages = const <_AiraloStorePackage>[];
      _flowStep = _EsimFlowStep.packageDetails;
      _hint = null;
      _error = null;
    });
    await _loadPackages();
    if (!mounted) return;
    setState(() {
      _orderQuantity = 1;
      _preferredPaymentMethod = _EsimPaymentMethod.card;
      _emailController.clear();
      _ccEmailController.clear();
      _notesController.clear();
    });
  }

  void _goToOrderDetails() {
    if (_selectedPackage == null) return;
    setState(() {
      _flowStep = _EsimFlowStep.orderDetails;
      _error = null;
      _hint = null;
    });
  }

  void _backFromDetails() {
    setState(() {
      if (_flowStep == _EsimFlowStep.orderDetails) {
        _flowStep = _EsimFlowStep.packageDetails;
      } else if (_flowStep == _EsimFlowStep.packageDetails) {
        _flowStep = _EsimFlowStep.countries;
      }
      _error = null;
      _hint = null;
    });
  }

  Future<void> _loadBackendConfig() async {
    setState(() => _loadingConfig = true);
    try {
      final resp = await http
          .get(_apiUri('/api/esim/airalo/config'))
          .timeout(const Duration(seconds: 20));
      final data = await _readJson(resp);
      if (!mounted) return;

      final lang = _esimPickString(data, const <String>[
        'defaultLang',
        'default_lang',
      ]);

      setState(() {
        _instructionLang = (lang == null || lang.isEmpty) ? 'en' : lang;
      });
    } catch (_) {
      // Keep optimistic state; package endpoint errors will give the exact reason.
    } finally {
      if (mounted) setState(() => _loadingConfig = false);
    }
  }

  Future<Map<String, dynamic>> _getPackagesRaw({
    String? countryCode,
    required String type,
    int limit = 50,
    int page = 1,
  }) async {
    final query = <String, String>{
      'type': type,
      'limit': '$limit',
      'page': '$page',
    };
    final cc = countryCode?.trim().toUpperCase();
    if (cc != null && cc.isNotEmpty) {
      query['countryCode'] = cc;
    }
    final resp = await http
        .get(_apiUri('/api/esim/airalo/packages', query))
        .timeout(const Duration(seconds: 35));
    final data = await _readJson(resp);

    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _EsimApiException(_extractError(data, resp.statusCode));
    }
    return data;
  }

  Future<List<_AiraloStorePackage>> _packagesQuery({
    String? countryCode,
    required String type,
    int limit = 80,
  }) async {
    final raw = await _getPackagesRaw(
      countryCode: countryCode,
      type: type,
      limit: limit,
      page: 1,
    );
    return _flattenPackages(raw);
  }

  Future<List<_AiraloStorePackage>> _packagesForTypeWithFallback({
    required List<String> types,
    String? countryCode,
    bool includeNoCountry = false,
  }) async {
    _EsimApiException? lastApiError;
    var hadSuccess = false;
    for (final rawType in types) {
      final type = rawType.trim();
      if (type.isEmpty) continue;
      final scopes = <String?>[
        if (countryCode != null && countryCode.trim().isNotEmpty) countryCode,
        if (includeNoCountry) null,
      ];
      if (scopes.isEmpty) scopes.add(null);

      for (final scope in scopes) {
        try {
          final rows = await _packagesQuery(countryCode: scope, type: type);
          hadSuccess = true;
          if (rows.isNotEmpty) return rows;
        } on _EsimApiException catch (e) {
          lastApiError = e;
        }
      }
    }
    if (!hadSuccess && lastApiError != null) throw lastApiError;
    return const <_AiraloStorePackage>[];
  }

  List<_AiraloStorePackage> _dedupePackages(List<_AiraloStorePackage> src) {
    final byKey = <String, _AiraloStorePackage>{};
    for (final pkg in src) {
      final key = '${pkg.countryCode}|${pkg.id}|${pkg.slug ?? ''}';
      byKey[key] = pkg;
    }
    return byKey.values.toList();
  }

  Future<void> _loadPackages() async {
    if (_loadingPackages) return;
    final cc = _selectedCountry.trim().toUpperCase();
    if (cc.isEmpty) return;
    setState(() {
      _loadingPackages = true;
      _hasRequestedPackages = true;
      _error = null;
      _hint = null;
    });

    try {
      var list = await _packagesForTypeWithFallback(
        types: const <String>['local'],
        countryCode: cc,
      );
      if (list.isEmpty) {
        list = await _packagesForTypeWithFallback(
          types: const <String>['regional', 'region'],
          countryCode: cc,
          includeNoCountry: true,
        );
      }
      if (list.isEmpty) {
        list = await _packagesForTypeWithFallback(
          types: const <String>['global', 'world'],
          countryCode: cc,
          includeNoCountry: true,
        );
      }
      if (!mounted) return;

      final deduped = _dedupePackages(list)
        ..sort((a, b) => (a.price ?? 999999).compareTo(b.price ?? 999999));
      final previousSelected = _selectedPackage;
      final keepSelected = previousSelected != null
          ? deduped.where((p) => p.id == previousSelected.id).toList()
          : const <_AiraloStorePackage>[];
      final segmentPackages = deduped.where(_packageMatchesSegment).toList();
      setState(() {
        _packages = deduped;
        _selectedPackage = keepSelected.isEmpty ? null : keepSelected[0];
        if (_selectedPackage != null &&
            !_packageMatchesSegment(_selectedPackage!)) {
          _selectedPackage = null;
        }
        if (_selectedPackage == null && segmentPackages.isNotEmpty) {
          _selectedPackage = segmentPackages[0];
        }
        if (_selectedPackage == null && _flowStep != _EsimFlowStep.countries) {
          _flowStep = _EsimFlowStep.countries;
        }
      });
      if (_packages.isEmpty) {
        _showHint('No eSIM packages found for ${_countryNameForCode(cc)}.');
      }
    } on _EsimApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Unable to load eSIM packages now.');
    } finally {
      if (mounted) setState(() => _loadingPackages = false);
    }
  }

  List<_AiraloStorePackage> _flattenPackages(Map<String, dynamic> root) {
    final out = <_AiraloStorePackage>[];
    final dataList = _esimAsList(root['data']);

    for (final countryRaw in dataList) {
      final countryObj = _esimFlatten(
        _esimAsMap(countryRaw) ?? const <String, dynamic>{},
      );
      final countryName = _esimPickString(countryObj, const <String>[
        'title',
        'name',
        'country',
      ]);
      final countryCode = _esimPickString(countryObj, const <String>[
        'country_code',
        'code',
        'slug',
      ]);
      final operators = _esimAsList(countryObj['operators']);

      if (operators.isEmpty) {
        out.add(
          _AiraloStorePackage.fromJson(<String, dynamic>{
            ...countryObj,
            'country': countryName,
            'country_code': countryCode,
          }),
        );
        continue;
      }

      for (final operatorRaw in operators) {
        final operatorObj = _esimFlatten(
          _esimAsMap(operatorRaw) ?? const <String, dynamic>{},
        );
        final operatorTitle = _esimPickString(operatorObj, const <String>[
          'title',
          'name',
          'slug',
        ]);
        final packages = _esimAsList(operatorObj['packages']);

        if (packages.isEmpty) {
          out.add(
            _AiraloStorePackage.fromJson(<String, dynamic>{
              ...countryObj,
              ...operatorObj,
              'country': countryName,
              'country_code': countryCode,
              'operator_title': operatorTitle,
            }),
          );
          continue;
        }

        for (final packageRaw in packages) {
          final packageObj = _esimFlatten(
            _esimAsMap(packageRaw) ?? const <String, dynamic>{},
          );
          out.add(
            _AiraloStorePackage.fromJson(<String, dynamic>{
              ...countryObj,
              ...operatorObj,
              ...packageObj,
              'country': countryName,
              'country_code': countryCode,
              'operator_title': operatorTitle,
            }),
          );
        }
      }
    }

    return out.where((p) => p.id.isNotEmpty).toList();
  }

  Future<_AiraloOrderSummary> _createOrder(
    _AiraloStorePackage pkg, {
    required int quantity,
    String? customerEmail,
    String? ccEmail,
    String? notes,
    String? paymentMethod,
  }) async {
    final payload = <String, dynamic>{
      'packageId': pkg.id,
      'quantity': quantity,
      'type': 'sim',
    };
    final reseller = widget.resellerId.trim();
    final agent = widget.agentName.trim();
    if (reseller.isNotEmpty) payload['resellerId'] = reseller;
    if (agent.isNotEmpty) payload['agentName'] = agent;
    final email = customerEmail?.trim() ?? '';
    final cc = ccEmail?.trim() ?? '';
    final rawNotes = notes?.trim() ?? '';
    final payment = paymentMethod?.trim() ?? '';
    if (email.isNotEmpty) payload['customerEmail'] = email;
    if (cc.isNotEmpty) payload['ccEmail'] = cc;
    if (rawNotes.isNotEmpty) payload['notes'] = rawNotes;
    if (payment.isNotEmpty) payload['paymentMethod'] = payment;

    final resp = await http
        .post(
          _apiUri('/api/esim/airalo/orders'),
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 35));
    final data = await _readJson(resp);

    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _EsimApiException(_extractError(data, resp.statusCode));
    }
    return _AiraloOrderSummary.fromResponse(data);
  }

  Future<Map<String, dynamic>?> _fetchInstructions(String simIccid) async {
    final resp = await http
        .get(
          _apiUri(
            '/api/esim/airalo/sims/${Uri.encodeComponent(simIccid)}/instructions',
            <String, String>{'lang': _instructionLang},
          ),
        )
        .timeout(const Duration(seconds: 35));
    final data = await _readJson(resp);

    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        data['ok'] == false) {
      throw _EsimApiException(_extractError(data, resp.statusCode));
    }
    return _esimAsMap(data['data']) ?? data;
  }

  Future<void> _openExternalUrl(String raw) async {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null) {
      _showError('Invalid URL: $raw');
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) _showError('Could not open URL.');
  }

  Future<void> _buyPackage(
    _AiraloStorePackage pkg, {
    required int quantity,
    String? customerEmail,
    String? ccEmail,
    String? notes,
    _EsimPaymentMethod? paymentMethod,
  }) async {
    if (_orderingPackageId != null) return;
    setState(() {
      _orderingPackageId = pkg.id;
      _error = null;
      _hint = null;
    });

    try {
      final order = await _createOrder(
        pkg,
        quantity: quantity,
        customerEmail: customerEmail,
        ccEmail: ccEmail,
        notes: notes,
        paymentMethod: paymentMethod == null
            ? null
            : _paymentMethodValue(paymentMethod),
      );
      Map<String, dynamic>? instructions;
      if (order.simIccid != null && order.simIccid!.isNotEmpty) {
        instructions = await _fetchInstructions(order.simIccid!);
      }

      if (!mounted) return;
      final paymentLabel = paymentMethod == null
          ? null
          : _paymentMethodLabel(paymentMethod);
      final fallbackTotal = pkg.price == null ? null : pkg.price! * quantity;
      final fallbackCurrency = (pkg.currency ?? 'USD').trim().toUpperCase();
      setState(() {
        _lastOrder = order;
        _lastInstructions = instructions;
        _orderHistory.insert(
          0,
          _EsimOrderHistoryItem(
            order: order,
            instructions: instructions,
            packageTitle: _packageListTitle(pkg),
            countryCode: pkg.countryCode.trim().toUpperCase(),
            quantity: quantity,
            paymentLabel: paymentLabel,
            createdAt: DateTime.now(),
            fallbackTotal: fallbackTotal,
            fallbackCurrency: fallbackCurrency,
          ),
        );
        if (_orderHistory.length > 30) {
          _orderHistory.removeRange(30, _orderHistory.length);
        }
      });
      unawaited(_persistHistory());
      unawaited(
        _printEsimReceipt(
          pkg: pkg,
          order: order,
          quantity: quantity,
          paymentMethod: paymentMethod,
          instructions: instructions,
        ),
      );
      final paymentText = paymentMethod == null
          ? ''
          : ' Payment: ${_paymentMethodLabel(paymentMethod)}.';
      _showHint('Order submitted successfully.$paymentText');
      _openOrderSheet(order, instructions);
    } on _EsimApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Unable to submit order.');
    } finally {
      if (mounted) setState(() => _orderingPackageId = null);
    }
  }

  Future<void> _submitSelectedPackageOrder() async {
    if (_paymentFlowBusy) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    final pkg = _selectedPackage;
    if (pkg == null) {
      _showError('Select a package first.');
      return;
    }

    final email = _emailController.text.trim();
    final ccEmail = _ccEmailController.text.trim();
    final notes = _notesController.text.trim();
    if (email.isNotEmpty && !_looksLikeEmail(email)) {
      _showError('Customer email is invalid.');
      return;
    }
    if (ccEmail.isNotEmpty && !_looksLikeEmail(ccEmail)) {
      _showError('CC email is invalid.');
      return;
    }
    if (_orderQuantity < 1 || _orderQuantity > 20) {
      _showError('Quantity must be between 1 and 20.');
      return;
    }

    setState(() => _paymentFlowBusy = true);
    try {
      final method = _preferredPaymentMethod;
      final paymentApproved = method == _EsimPaymentMethod.cash
          ? await _runTimedPaymentStep(
              title: 'Cash Payment',
              progressLabel: 'Collect cash from customer...',
              doneLabel: 'Cash received. Complete this order?',
              doneIcon: Icons.payments_rounded,
            )
          : await _runCardPayment(pkg);

      if (!paymentApproved) {
        _showHint('Payment not completed.');
        return;
      }

      await _buyPackage(
        pkg,
        quantity: _orderQuantity,
        customerEmail: email.isEmpty ? null : email,
        ccEmail: ccEmail.isEmpty ? null : ccEmail,
        notes: notes.isEmpty ? null : notes,
        paymentMethod: method,
      );
    } finally {
      if (mounted) setState(() => _paymentFlowBusy = false);
    }
  }

  Future<void> _refreshLastInstructions() async {
    final order = _lastOrder;
    if (order == null || order.simIccid == null || order.simIccid!.isEmpty) {
      _showError('No SIM ICCID available for instructions.');
      return;
    }

    setState(() => _loadingInstructions = true);
    try {
      final instructions = await _fetchInstructions(order.simIccid!);
      if (!mounted) return;
      setState(() => _lastInstructions = instructions);
      _showHint('Installation instructions updated.');
    } on _EsimApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Unable to refresh instructions.');
    } finally {
      if (mounted) setState(() => _loadingInstructions = false);
    }
  }

  String? _firstNonEmpty(Iterable<String?> values) {
    for (final raw in values) {
      final v = (raw ?? '').trim();
      if (v.isNotEmpty) return v;
    }
    return null;
  }

  String _normalizeInstallKey(String raw) {
    return raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  }

  String? _findNestedStringByKeys(dynamic node, Set<String> wantedKeys) {
    if (node is Map) {
      for (final entry in node.entries) {
        final key = _normalizeInstallKey(entry.key.toString());
        if (!wantedKeys.contains(key)) continue;
        final text = (entry.value ?? '').toString().trim();
        if (text.isNotEmpty) return text;
      }
      for (final value in node.values) {
        final found = _findNestedStringByKeys(value, wantedKeys);
        if (found != null) return found;
      }
      return null;
    }
    if (node is List) {
      for (final item in node) {
        final found = _findNestedStringByKeys(item, wantedKeys);
        if (found != null) return found;
      }
      return null;
    }
    return null;
  }

  String _chunkForReceipt(String raw, {int chunk = 34}) {
    final text = raw.trim();
    if (text.isEmpty || text.length <= chunk) return text;
    final out = StringBuffer();
    for (var i = 0; i < text.length; i += chunk) {
      if (i > 0) out.writeln();
      final end = (i + chunk > text.length) ? text.length : i + chunk;
      out.write(text.substring(i, end));
    }
    return out.toString();
  }

  bool _looksLikeQrImageUrl(String? raw) {
    final v = (raw ?? '').trim();
    if (v.isEmpty) return false;
    final lower = v.toLowerCase();
    if (!(lower.startsWith('http://') || lower.startsWith('https://'))) {
      return false;
    }
    if (lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.svg')) {
      return true;
    }
    if (lower.contains('/qrcode') ||
        lower.contains('/qr-code') ||
        lower.contains('qr_code') ||
        lower.contains('qrcode_image')) {
      return true;
    }
    return false;
  }

  String? _buildLpaActivationPayload({
    required String? smdpAddressRaw,
    String? activationCodeRaw,
    String? confirmationCodeRaw,
  }) {
    final smdp = (smdpAddressRaw ?? '').trim();
    if (smdp.isEmpty) return null;
    if (smdp.toUpperCase().startsWith('LPA:')) return smdp;

    final activationCode = (activationCodeRaw ?? '').trim();
    final confirmationCode = (confirmationCodeRaw ?? '').trim();
    if (activationCode.isEmpty) return null;
    if (confirmationCode.isNotEmpty) {
      return 'LPA:1\$$smdp\$$activationCode\$$confirmationCode';
    }
    return 'LPA:1\$$smdp\$$activationCode';
  }

  String? _bestInstallQrPayload({
    String? directInstallUrl,
    String? qrCodeUrl,
    String? lpa,
    String? activationCode,
    String? confirmationCode,
  }) {
    final lpaPayload = _buildLpaActivationPayload(
      smdpAddressRaw: lpa,
      activationCodeRaw: activationCode,
      confirmationCodeRaw: confirmationCode,
    );
    if ((lpaPayload ?? '').isNotEmpty) return lpaPayload;
    final direct = (directInstallUrl ?? '').trim();
    if (direct.isNotEmpty) return direct;
    final qrUrl = (qrCodeUrl ?? '').trim();
    if (qrUrl.isNotEmpty && !_looksLikeQrImageUrl(qrUrl)) return qrUrl;
    return null;
  }

  String _esimReceiptTimestamp(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}';
  }

  String _esimReceiptAmount(
    _AiraloStorePackage pkg,
    _AiraloOrderSummary order,
    int quantity,
  ) {
    final fromOrder = (order.totalPriceLabel ?? '').trim();
    if (fromOrder.isNotEmpty) return fromOrder;
    if (pkg.price == null) return pkg.priceLabel;
    final currency = (pkg.currency ?? order.currency ?? 'USD')
        .trim()
        .toUpperCase();
    final total = pkg.price! * quantity;
    return '\$${total.toStringAsFixed(2)} $currency';
  }

  Future<Uint8List> _buildEsimReceiptPdf({
    required _AiraloStorePackage pkg,
    required _AiraloOrderSummary order,
    required int quantity,
    _EsimPaymentMethod? paymentMethod,
    Map<String, dynamic>? instructions,
  }) async {
    final wantedSmdpKeys = <String>{
      'lpa',
      'smdp_address',
      'sm_dp_plus',
      'sm_dp',
      'smdp',
    };
    final wantedActivationKeys = <String>{
      'activation_code',
      'matching_id',
      'code',
    };
    final wantedConfirmationKeys = <String>{'confirmation_code'};
    final wantedDirectInstallKeys = <String>{
      'direct_apple_installation_url',
      'direct_installation_url',
      'direct_install_url',
      'ios_direct_install_url',
    };
    final wantedQrKeys = <String>{
      'qrcode_url',
      'qr_code_url',
      'qr_url',
      'installation_qr_url',
    };
    final wantedIccidKeys = <String>{'iccid', 'sim_iccid', 'sim_id'};

    final lpa = _firstNonEmpty(<String?>[
      order.lpa,
      _findNestedStringByKeys(instructions, wantedSmdpKeys),
    ]);
    final activationCode = _firstNonEmpty(<String?>[
      order.matchingId,
      _findNestedStringByKeys(instructions, wantedActivationKeys),
    ]);
    final confirmationCode = _firstNonEmpty(<String?>[
      _findNestedStringByKeys(instructions, wantedConfirmationKeys),
    ]);
    final directInstallUrl = _firstNonEmpty(<String?>[
      order.directInstallUrl,
      _findNestedStringByKeys(instructions, wantedDirectInstallKeys),
    ]);
    final qrCodeUrl = _firstNonEmpty(<String?>[
      order.qrCodeUrl,
      _findNestedStringByKeys(instructions, wantedQrKeys),
    ]);
    final simIccid = _firstNonEmpty(<String?>[
      order.simIccid,
      _findNestedStringByKeys(instructions, wantedIccidKeys),
    ]);
    final payment = paymentMethod == null
        ? 'n/a'
        : _paymentMethodLabel(paymentMethod);
    final status = order.statusLabel.trim().isEmpty
        ? 'n/a'
        : order.statusLabel.trim();
    final amountLabel = _esimReceiptAmount(pkg, order, quantity);
    final countryCode = pkg.countryCode.trim().toUpperCase();
    final countryName = _countryNameForCode(countryCode);
    final createdAtLabel = _esimReceiptTimestamp(DateTime.now());
    final installQrPayload = _bestInstallQrPayload(
      directInstallUrl: directInstallUrl,
      qrCodeUrl: qrCodeUrl,
      lpa: lpa,
      activationCode: activationCode,
      confirmationCode: confirmationCode,
    );
    final installGuideKeys = instructions == null
        ? ''
        : instructions.keys
              .map((k) => k.toString().trim())
              .where((k) => k.isNotEmpty)
              .take(8)
              .join(', ');

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: pdf.PdfPageFormat.roll57,
        margin: const pw.EdgeInsets.all(6),
        build: (_) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  'SEZA eSIM',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  'INSTALL RECEIPT',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                'Date: $createdAtLabel',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text(
                'Agent: ${widget.agentName.trim().isEmpty ? 'Agent' : widget.agentName.trim()}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text(
                'Reseller: ${widget.resellerId.trim().isEmpty ? 'Unknown' : widget.resellerId.trim()}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text(
                'Order: ${order.id}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 4),
              pw.Divider(),
              pw.Text(
                'Package: ${pkg.dataLabel}',
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'Validity: ${pkg.validityLabel}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text(
                'Country: $countryName ($countryCode)',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text('Qty: $quantity', style: const pw.TextStyle(fontSize: 8)),
              pw.Text(
                'Payment: $payment',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text(
                'Total: $amountLabel',
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Divider(),
              pw.Text(
                'STATUS: $status',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              if ((simIccid ?? '').isNotEmpty) ...[
                pw.Text(
                  'SIM ICCID:',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _chunkForReceipt(simIccid!),
                  style: const pw.TextStyle(fontSize: 8),
                ),
                pw.SizedBox(height: 2),
              ],
              if ((lpa ?? '').isNotEmpty) ...[
                pw.Text(
                  'SM-DP+ (LPA):',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _chunkForReceipt(lpa!),
                  style: const pw.TextStyle(fontSize: 8),
                ),
                pw.SizedBox(height: 2),
              ],
              if ((activationCode ?? '').isNotEmpty) ...[
                pw.Text(
                  'Matching ID:',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _chunkForReceipt(activationCode!),
                  style: const pw.TextStyle(fontSize: 8),
                ),
                pw.SizedBox(height: 2),
              ],
              if ((confirmationCode ?? '').isNotEmpty) ...[
                pw.Text(
                  'Confirmation Code:',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _chunkForReceipt(confirmationCode!),
                  style: const pw.TextStyle(fontSize: 8),
                ),
                pw.SizedBox(height: 2),
              ],
              if ((directInstallUrl ?? '').isNotEmpty) ...[
                pw.Text(
                  'Direct Install URL:',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _chunkForReceipt(directInstallUrl!),
                  style: const pw.TextStyle(fontSize: 7),
                ),
                pw.SizedBox(height: 2),
              ],
              if ((qrCodeUrl ?? '').isNotEmpty &&
                  !_looksLikeQrImageUrl(qrCodeUrl)) ...[
                pw.Text(
                  'QR Install URL:',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _chunkForReceipt(qrCodeUrl!),
                  style: const pw.TextStyle(fontSize: 7),
                ),
                pw.SizedBox(height: 2),
              ],
              if ((qrCodeUrl ?? '').isNotEmpty &&
                  _looksLikeQrImageUrl(qrCodeUrl)) ...[
                pw.Text(
                  'QR URL points to image only.',
                  style: pw.TextStyle(
                    fontSize: 7,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 2),
              ],
              if (installGuideKeys.isNotEmpty) ...[
                pw.Text(
                  'Guide Keys:',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _chunkForReceipt(installGuideKeys),
                  style: const pw.TextStyle(fontSize: 7),
                ),
                pw.SizedBox(height: 3),
              ],
              if ((installQrPayload ?? '').isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Center(
                  child: pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: installQrPayload!,
                    width: 84,
                    height: 84,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Scan to open install link',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
              pw.SizedBox(height: 6),
              pw.Center(
                child: pw.Text(
                  'Keep this receipt for setup support',
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ),
            ],
          );
        },
      ),
    );
    return Uint8List.fromList(await doc.save());
  }

  Future<void> _printEsimReceipt({
    required _AiraloStorePackage pkg,
    required _AiraloOrderSummary order,
    required int quantity,
    _EsimPaymentMethod? paymentMethod,
    Map<String, dynamic>? instructions,
  }) async {
    try {
      final bytes = await _buildEsimReceiptPdf(
        pkg: pkg,
        order: order,
        quantity: quantity,
        paymentMethod: paymentMethod,
        instructions: instructions,
      );
      final name =
          'seza_esim_${order.id.trim().isEmpty ? DateTime.now().millisecondsSinceEpoch : order.id.trim()}.pdf';
      var printed = false;

      try {
        final info = await Printing.info();
        if (info.directPrint && info.canListPrinters) {
          final printers = await Printing.listPrinters();
          final available = printers.where((p) => p.isAvailable).toList();
          if (available.isNotEmpty) {
            Printer? preferred;
            for (final p in available) {
              final hay = '${p.name} ${p.model ?? ''} ${p.url}'.toLowerCase();
              if (hay.contains('receiptservice') ||
                  hay.contains('receipt') ||
                  hay.contains('thermal') ||
                  hay.contains('pos') ||
                  hay.contains('h10')) {
                preferred = p;
                break;
              }
            }
            for (final p in available) {
              if (p.isDefault) {
                preferred = p;
                break;
              }
            }
            preferred ??= available.isEmpty ? null : available[0];
            if (preferred == null) {
              _showError('No Android printer available right now.');
              return;
            }
            printed = await Printing.directPrintPdf(
              printer: preferred,
              name: name,
              format: pdf.PdfPageFormat.roll57,
              onLayout: (_) async => bytes,
            );
          }
        }
      } catch (_) {
        // Continue with print dialog fallback.
      }

      if (!printed) {
        printed = await Printing.layoutPdf(
          name: name,
          format: pdf.PdfPageFormat.roll57,
          onLayout: (_) async => bytes,
        );
      }

      if (!mounted) return;
      if (printed) {
        _showHint('Receipt printed with install info.');
      } else {
        _showHint('Receipt not printed. Install info remains in Order Result.');
      }
    } catch (_) {
      if (!mounted) return;
      _showHint(
        'Could not print receipt, but order/install info is available.',
      );
    }
  }

  _EsimPaymentMethod? _paymentMethodFromLabel(String? raw) {
    final label = (raw ?? '').trim().toLowerCase();
    if (label == 'cash') return _EsimPaymentMethod.cash;
    if (label == 'card') return _EsimPaymentMethod.card;
    return null;
  }

  _AiraloStorePackage _packageFromHistory(_EsimOrderHistoryItem item) {
    final qty = item.quantity <= 0 ? 1 : item.quantity;
    final unitPrice = item.fallbackTotal == null
        ? null
        : item.fallbackTotal! / qty;
    return _AiraloStorePackage(
      id: (item.order.packageId ?? item.order.id).trim(),
      slug: null,
      type: 'local',
      title: item.packageTitle,
      countryName: _countryNameForCode(item.countryCode),
      countryCode: item.countryCode,
      operatorName: null,
      network: null,
      dataText: item.packageTitle,
      validityDays: null,
      isUnlimited: item.packageTitle.toLowerCase().contains('unlimited'),
      price: unitPrice,
      currency: item.fallbackCurrency,
    );
  }

  Future<void> _reprintHistoryReceipt(_EsimOrderHistoryItem item) async {
    _showHint('Reprinting receipt...');
    await _printEsimReceipt(
      pkg: _packageFromHistory(item),
      order: item.order,
      quantity: item.quantity <= 0 ? 1 : item.quantity,
      paymentMethod: _paymentMethodFromLabel(item.paymentLabel),
      instructions: item.instructions,
    );
  }

  void _openOrderSheet(
    _AiraloOrderSummary order,
    Map<String, dynamic>? instructions,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Order Result',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Order ID: ${order.id}',
                  style: const TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Status: ${order.statusLabel}',
                  style: const TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'SIM ICCID: ${order.simIccid ?? '---'}',
                  style: const TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (order.totalPriceLabel != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Total: ${order.totalPriceLabel}',
                    style: const TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (order.lpa != null && order.lpa!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'SM-DP+ (LPA): ${order.lpa}',
                    style: const TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (order.matchingId != null &&
                    order.matchingId!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Matching ID: ${order.matchingId}',
                    style: const TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (order.directInstallUrl != null &&
                        order.directInstallUrl!.isNotEmpty)
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _openExternalUrl(order.directInstallUrl!),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Direct Install'),
                        ),
                      ),
                    if (order.directInstallUrl != null &&
                        order.directInstallUrl!.isNotEmpty &&
                        order.qrCodeUrl != null &&
                        order.qrCodeUrl!.isNotEmpty)
                      const SizedBox(width: 8),
                    if (order.qrCodeUrl != null && order.qrCodeUrl!.isNotEmpty)
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _openExternalUrl(order.qrCodeUrl!),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF334155),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('QR URL'),
                        ),
                      ),
                  ],
                ),
                if (instructions != null) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Installation Instructions',
                    style: TextStyle(color: ink, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F8FA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: SelectableText(
                      const JsonEncoder.withIndent('  ').convert(instructions),
                      style: const TextStyle(
                        color: ink,
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _chip(String text, {bool active = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? const Color(0x1AF68B2E) : panel,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: active ? accent : stroke),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: active ? accent : muted,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _flowStepBadge(String index, String label, {bool active = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: active ? const Color(0x1AF68B2E) : panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: active ? accent : stroke),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: accent,
              shape: BoxShape.circle,
            ),
            child: Text(
              index,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: active ? accent : muted,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _posSummaryBar() {
    final count = _packages.length;
    final inventoryText = _loadingPackages
        ? 'Syncing live prices...'
        : '$count package${count == 1 ? '' : 's'} ready';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stroke),
      ),
      child: Row(
        children: [
          const Icon(Icons.point_of_sale_rounded, color: accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              inventoryText,
              style: const TextStyle(
                color: muted,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          Text(
            '${_flowLabel(_flowStep)} • $_selectedCountry',
            style: const TextStyle(
              color: ink,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerPanel() {
    final agent = widget.agentName.trim().isEmpty
        ? 'Agent'
        : widget.agentName.trim();
    final reseller = widget.resellerId.trim().isEmpty
        ? 'Unknown'
        : widget.resellerId.trim();
    final availableBalance = widget.walletBalanceHTG ?? 0;
    return AnimatedSlide(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      offset: _headerAnimatedIn ? Offset.zero : const Offset(0, 0.06),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOut,
        opacity: _headerAnimatedIn ? 1 : 0,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: stroke),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ScaleTransition(
                    scale: _travelBadgeScale,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1AF68B2E),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: accent),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _posPulseController,
                            child: const Icon(
                              Icons.flight_takeoff_rounded,
                              color: accent,
                              size: 14,
                            ),
                            builder: (_, child) {
                              return Transform.translate(
                                offset: Offset(_travelIconShift.value, 0),
                                child: Transform.rotate(
                                  angle: _travelIconTilt.value,
                                  child: child,
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 5),
                          const Text(
                            'TRAVEL SALE',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.public_rounded, color: accent, size: 20),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Seza eSIM Travel Sales',
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w900,
                  fontSize: 26,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Sell travel-ready eSIMs fast for every destination.',
                style: TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: stroke),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: stroke),
                      ),
                      child: const Icon(
                        Icons.badge_rounded,
                        color: ink,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            agent,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Reseller: $reseller',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Available balance: ${availableBalance.toStringAsFixed(2)} HTG',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _chip('${_flowLabel(_flowStep)} Flow', active: true),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _flowStepBadge(
                      '1',
                      'Country',
                      active: _flowStep == _EsimFlowStep.countries,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _flowStepBadge(
                      '2',
                      'Package',
                      active: _flowStep == _EsimFlowStep.packageDetails,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _flowStepBadge(
                      '3',
                      'Order',
                      active: _flowStep == _EsimFlowStep.orderDetails,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchBar() {
    return Container(
      decoration: BoxDecoration(
        color: fieldBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF6B66B), width: 1.3),
      ),
      child: Row(
        children: [
          const SizedBox(width: 12),
          const Icon(Icons.search_rounded, color: accent, size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              onSubmitted: (raw) {
                final resolved = _resolveCountryCode(raw);
                if (resolved == null) {
                  _showHint('Type a valid country code (example: US, FR, HT).');
                  return;
                }
                final exact = _countries
                    .where((c) => c.code == resolved)
                    .toList();
                final matchedCountry = exact.isEmpty ? null : exact[0];
                if (matchedCountry != null) {
                  unawaited(_selectCountry(matchedCountry));
                  return;
                }
                setState(() {
                  _selectedCountry = resolved;
                  _flowStep = _EsimFlowStep.packageDetails;
                });
                unawaited(_loadPackages());
              },
              textInputAction: TextInputAction.search,
              cursorColor: accent,
              style: const TextStyle(
                color: Color(0xFF7C2D12),
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
              decoration: InputDecoration(
                hintText: 'Where do you need an eSIM?',
                hintStyle: const TextStyle(
                  color: Color(0xFFA16207),
                  fontWeight: FontWeight.w700,
                ),
                filled: true,
                fillColor: fieldBg,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (_searchController.text.trim().isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close_rounded, color: accent),
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
            ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }

  Widget _countryRow(_AiraloCountryOption country) {
    final selected = country.code == _selectedCountry;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _selectCountry(country),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? const Color(0x1AF68B2E) : card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? accent : stroke),
        ),
        child: Row(
          children: [
            _countryFlagImage(
              country.code,
              width: 28,
              height: 20,
              emojiSize: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                country.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ink, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              country.code,
              style: TextStyle(
                color: selected ? accent : muted,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _countryListPanel() {
    if (_loadingCountries) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: accent),
      );
    }

    final rows = _visibleCountries;
    if (rows.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: stroke),
        ),
        child: const Text(
          'No countries found for this search.',
          style: TextStyle(color: muted, fontWeight: FontWeight.w800),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stroke),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            _countryRow(rows[i]),
            if (i != rows.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _countryContextPanel() {
    final countryName = _countryNameForCode(_selectedCountry);
    final operators = _packages
        .map((p) => p.operatorLabel.trim())
        .where((o) => o.isNotEmpty)
        .toSet()
        .toList();
    final operatorLabel = operators.isEmpty
        ? 'Airalo'
        : operators.length <= 2
        ? operators.join(', ')
        : '${operators.take(2).join(', ')} +${operators.length - 2} other';
    final networkRows = _packages
        .map((p) => (p.network ?? '').trim())
        .where((n) => n.isNotEmpty)
        .toList();
    final networkLabel = networkRows.isEmpty ? '4G/LTE' : networkRows[0];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            InkWell(
              onTap: _backFromDetails,
              borderRadius: BorderRadius.circular(999),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 28,
                  color: ink,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              countryName,
              style: const TextStyle(
                color: ink,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE9E4DD)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12000000),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F6F2),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE8E4DE)),
                    ),
                    child: _countryFlagImage(
                      _selectedCountry,
                      width: 58,
                      height: 42,
                      radius: 8,
                      emojiSize: 36,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          countryName,
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 22,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          operatorLabel,
                          style: const TextStyle(
                            color: muted2,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          networkLabel,
                          style: const TextStyle(
                            color: muted,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.phone_iphone_rounded, color: ink, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Is this device compatible?',
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE1F4ED),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFC5E7DA)),
                    ),
                    child: const Text(
                      '✓ Yes',
                      style: TextStyle(
                        color: Color(0xFF064E3B),
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _packagesPanel() {
    if (!_hasRequestedPackages) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: stroke),
        ),
        child: const Text(
          'Select a country to load available packages.',
          style: TextStyle(color: muted, fontWeight: FontWeight.w800),
        ),
      );
    }
    if (_loadingPackages) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator(color: accent)),
      );
    }
    if (_packages.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: stroke),
        ),
        child: const Text(
          'No packages found from backend for current country.',
          style: TextStyle(color: muted, fontWeight: FontWeight.w800),
        ),
      );
    }
    final rows = _visiblePackagesBySegment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _packageSegmentToggle(),
        const SizedBox(height: 12),
        const Text(
          'Choose your package',
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: stroke),
            ),
            child: Text(
              _packageSegment == _EsimPackageSegment.unlimited
                  ? 'No unlimited packages for this country.'
                  : 'No standard packages for this country.',
              style: const TextStyle(color: muted, fontWeight: FontWeight.w800),
            ),
          )
        else ...[
          ...rows.map(_packageCard),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _selectedPackage == null ? null : _goToOrderDetails,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF4E8DB),
                foregroundColor: const Color(0xFF111111),
                disabledBackgroundColor: const Color(0xFFE8DFD5),
                disabledForegroundColor: const Color(0xFF9CA3AF),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFE9D7C5)),
                ),
              ),
              child: const Text(
                'Buy now',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _packageSegmentToggle() {
    Widget cell(_EsimPackageSegment value, String label) {
      final selected = _packageSegment == value;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (_packageSegment == value) return;
            setState(() {
              _packageSegment = value;
              if (_selectedPackage != null &&
                  !_packageMatchesSegment(_selectedPackage!)) {
                final rows = _visiblePackagesBySegment;
                _selectedPackage = rows.isEmpty ? null : rows[0];
              }
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF101111) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? Colors.white : ink,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFF2ECE6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6DAD0)),
      ),
      child: Row(
        children: [
          cell(_EsimPackageSegment.standard, 'Standard'),
          const SizedBox(width: 4),
          cell(_EsimPackageSegment.unlimited, 'Unlimited'),
        ],
      ),
    );
  }

  Widget _packageCard(_AiraloStorePackage pkg) {
    final selected = _selectedPackage?.id == pkg.id;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () {
        setState(() => _selectedPackage = pkg);
        _goToOrderDetails();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? accent : const Color(0xFFE8E4DE),
            width: selected ? 1.5 : 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 12,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fieldBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8E4DE)),
              ),
              child: _countryFlagImage(
                pkg.countryCode,
                width: 42,
                height: 30,
                radius: 7,
                emojiSize: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _packageListTitle(pkg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    pkg.dataLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: muted2,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  pkg.priceAmountLabel,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pkg.currencyCodeLabel,
                  style: const TextStyle(
                    color: muted2,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                if (selected) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x1AF68B2E),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x66F68B2E)),
                    ),
                    child: const Text(
                      'Selected',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _packageDetailsPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _countryContextPanel(),
        const SizedBox(height: 12),
        _packagesPanel(),
      ],
    );
  }

  Widget _orderDetailsPanel() {
    final pkg = _selectedPackage;
    if (pkg == null) return const SizedBox.shrink();
    final busy = _orderingPackageId == pkg.id || _paymentFlowBusy;

    Widget paymentOption({
      required _EsimPaymentMethod method,
      required IconData icon,
      required Color iconColor,
      required String subtitle,
    }) {
      final selected = _preferredPaymentMethod == method;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: busy
              ? null
              : () => setState(() => _preferredPaymentMethod = method),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFE0F2FE)
                  : const Color(0xFFFFF6EB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? const Color(0xFF0284C7)
                    : const Color(0xFFF4BD7A),
                width: selected ? 1.4 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: iconColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _paymentMethodLabel(method),
                        style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: muted2,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _countryContextPanel(),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: stroke),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Order Details',
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Selected: ${_packageListTitle(pkg)}',
                style: const TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Quantity',
                style: TextStyle(color: ink, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _qtyButton(
                    icon: Icons.remove_rounded,
                    onTap: () {
                      setState(() {
                        if (_orderQuantity > 1) _orderQuantity -= 1;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: panel,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: stroke),
                      ),
                      child: Text(
                        '$_orderQuantity',
                        style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _qtyButton(
                    icon: Icons.add_rounded,
                    onTap: () {
                      setState(() {
                        if (_orderQuantity < 20) _orderQuantity += 1;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Payment Method',
                style: TextStyle(color: ink, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  paymentOption(
                    method: _EsimPaymentMethod.card,
                    icon: Icons.credit_card_rounded,
                    iconColor: const Color(0xFF1D4ED8),
                    subtitle: 'Recommended',
                  ),
                  const SizedBox(width: 8),
                  paymentOption(
                    method: _EsimPaymentMethod.cash,
                    icon: Icons.payments_rounded,
                    iconColor: const Color(0xFF15803D),
                    subtitle: 'Take cash in store',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _inputField(
                controller: _emailController,
                label: 'Email Address (Optional)',
                hint: 'your.email@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 8),
              _inputField(
                controller: _ccEmailController,
                label: 'CC Email Address (Optional)',
                hint: 'cc.email@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 8),
              _inputField(
                controller: _notesController,
                label: 'Order Notes (Optional)',
                hint: 'Add any notes about this order...',
                maxLines: 3,
                maxLength: 200,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: busy ? null : _submitSelectedPackageOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0EA5E9),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Pay ${_orderTotalLabel(pkg)}',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _qtyButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: const Color(0xFFE0F2FE),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: const Color(0xFF0284C7)),
        ),
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType? keyboardType,
    int maxLines = 1,
    int? maxLength,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF9A3412),
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          maxLength: maxLength,
          style: const TextStyle(
            color: Color(0xFF7C2D12),
            fontWeight: FontWeight.w800,
          ),
          cursorColor: accent,
          decoration: InputDecoration(
            counterText: '',
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0xFFA16207),
              fontWeight: FontWeight.w700,
            ),
            filled: true,
            fillColor: const Color(0xFFFFF3E2),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFF4BD7A),
                width: 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: accent, width: 1.6),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
        ),
      ],
    );
  }

  String _orderTotalLabel(_AiraloStorePackage pkg) {
    if (pkg.price == null) return pkg.priceLabel;
    final total = pkg.price! * _orderQuantity;
    final cc = (pkg.currency ?? 'USD').trim().toUpperCase();
    return '\$${total.toStringAsFixed(2)} $cc';
  }

  Widget _lastOrderPanel() {
    final order = _lastOrder;
    if (order == null) return const SizedBox.shrink();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.receipt_long_rounded,
                color: Color(0xFF0C4A6E),
                size: 18,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'Last Order',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w900),
                ),
              ),
              _statusBadge(order.statusLabel),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'ID: ${order.id}',
            style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'SIM ICCID: ${order.simIccid ?? "---"}',
            style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _loadingInstructions
                      ? null
                      : _refreshLastInstructions,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: const BorderSide(color: primary),
                  ),
                  child: _loadingInstructions
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'Refresh Guides',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _openOrderSheet(order, _lastInstructions),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: const BorderSide(color: accent),
                  ),
                  child: const Text(
                    'View Result',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _historyRow(_EsimOrderHistoryItem item) {
    final totalText = item.totalLabel;
    final paymentText = item.paymentLabel ?? 'n/a';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAF2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF3E2CC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _countryFlagImage(
                item.countryCode,
                width: 26,
                height: 18,
                emojiSize: 15,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.packageTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _statusBadge(item.order.statusLabel),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 14, color: muted2),
              const SizedBox(width: 4),
              Text(
                _historyTimeLabel(item.createdAt),
                style: const TextStyle(
                  color: muted2,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.payments_rounded, size: 14, color: muted2),
              const SizedBox(width: 4),
              Text(
                paymentText,
                style: const TextStyle(
                  color: muted2,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              if (totalText != null && totalText.isNotEmpty)
                Text(
                  totalText,
                  style: const TextStyle(
                    color: Color(0xFF0F766E),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Order ${item.order.id} • Qty ${item.quantity}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _reprintHistoryReceipt(item),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.print_rounded, size: 14),
                label: const Text(
                  'Reprint',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => _openOrderSheet(item.order, item.instructions),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Details',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _historyPanel() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                color: Color(0xFF7C3AED),
                size: 18,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'Historique',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w900),
                ),
              ),
              _chip(
                '${_orderHistory.length} sale${_orderHistory.length == 1 ? '' : 's'}',
              ),
              if (_orderHistory.isNotEmpty) ...[
                IconButton(
                  tooltip: 'Clear history',
                  onPressed: () {
                    setState(_orderHistory.clear);
                    unawaited(_persistHistory());
                  },
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_sweep_rounded,
                    size: 18,
                    color: Color(0xFF9A3412),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _orderHistory.isEmpty
                ? const Padding(
                    key: ValueKey<String>('history-empty'),
                    padding: EdgeInsets.fromLTRB(2, 4, 2, 2),
                    child: Text(
                      'No sales yet. Completed orders will appear here.',
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  )
                : Column(
                    key: ValueKey<int>(_orderHistory.length),
                    children: [
                      for (
                        var i = 0;
                        i < _orderHistory.length && i < 8;
                        i++
                      ) ...[
                        _historyRow(_orderHistory[i]),
                        if (i < _orderHistory.length - 1 && i < 7)
                          const SizedBox(height: 8),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _stepContent(bool onCountryStep) {
    if (onCountryStep) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _headerPanel(),
          const SizedBox(height: 10),
          _serviceAssistantSection(
            context,
            serviceKey: 'esim',
            resellerId: widget.resellerId,
            accentColor: accent,
            backgroundColor: card,
            borderColor: stroke,
            titleColor: ink,
            bodyColor: muted,
          ),
          const SizedBox(height: 10),
          _searchBar(),
          const SizedBox(height: 8),
          const SizedBox(height: 4),
          Text(
            'Country: ${_countryNameForCode(_selectedCountry)} ($_selectedCountry)',
            style: const TextStyle(
              color: muted,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          _posSummaryBar(),
          const SizedBox(height: 8),
          _lastOrderPanel(),
          _historyPanel(),
          const SizedBox(height: 10),
          const Text(
            'Step 1: Choose Country',
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          _countryListPanel(),
        ],
      );
    }

    if (_flowStep == _EsimFlowStep.packageDetails) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _serviceAssistantSection(
            context,
            serviceKey: 'esim',
            resellerId: widget.resellerId,
            accentColor: accent,
            backgroundColor: card,
            borderColor: stroke,
            titleColor: ink,
            bodyColor: muted,
          ),
          const SizedBox(height: 10),
          _packageDetailsPanel(),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _serviceAssistantSection(
          context,
          serviceKey: 'esim',
          resellerId: widget.resellerId,
          accentColor: accent,
          backgroundColor: card,
          borderColor: stroke,
          titleColor: ink,
          bodyColor: muted,
        ),
        const SizedBox(height: 10),
        _orderDetailsPanel(),
      ],
    );
  }

  Future<void> _confirmExitToServices() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: card,
          title: const Text('Quitter eSIM ?', style: TextStyle(color: ink)),
          content: const Text(
            'Appuyez sur Reject pour revenir à la page Services.',
            style: TextStyle(color: muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Rester'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Reject'),
            ),
          ],
        );
      },
    );

    if (shouldExit != true || !mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final onCountryStep = _flowStep == _EsimFlowStep.countries;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_flowStep != _EsimFlowStep.countries) {
          _backFromDetails();
          return;
        }
        _confirmExitToServices();
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: onCountryStep
            ? AppBar(
                backgroundColor: bg,
                elevation: 0,
                automaticallyImplyLeading: false,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, color: ink),
                  onPressed: _confirmExitToServices,
                ),
                centerTitle: true,
                title: const Text(
                  'Seza eSim POS',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                  ),
                ),
                actions: [
                  _serviceAiActionButton(
                    context,
                    serviceKey: 'esim',
                    resellerId: widget.resellerId,
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: () async {
                      await _loadCountries();
                      await _loadPackages();
                    },
                    icon: const Icon(Icons.refresh_rounded, color: ink),
                  ),
                ],
              )
            : null,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              if (onCountryStep) {
                await _loadCountries();
              }
              await _loadPackages();
            },
            color: accent,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final slide = Tween<Offset>(
                      begin: const Offset(0.04, 0),
                      end: Offset.zero,
                    ).animate(animation);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(position: slide, child: child),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey<int>(_flowStep.index),
                    child: _stepContent(onCountryStep),
                  ),
                ),
                if (_loadingConfig) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(color: primary, minHeight: 2.4),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE4E6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: Color(0xFF7F1D1D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                if (_hint != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF2E6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFFD1A8)),
                    ),
                    child: Text(
                      _hint!,
                      style: const TextStyle(
                        color: Color(0xFF7C2D12),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimedProgressConfirmDialog extends StatefulWidget {
  final String title;
  final String progressLabel;
  final String doneLabel;
  final IconData doneIcon;
  final String actionLabel;

  const _TimedProgressConfirmDialog({
    required this.title,
    required this.progressLabel,
    required this.doneLabel,
    required this.doneIcon,
    required this.actionLabel,
  });

  @override
  State<_TimedProgressConfirmDialog> createState() =>
      _TimedProgressConfirmDialogState();
}

class _StripeCheckoutQrDialog extends StatefulWidget {
  final String checkoutUrl;
  final Future<bool> Function() waitForPayment;
  final Future<void> Function() onOpenLink;

  const _StripeCheckoutQrDialog({
    required this.checkoutUrl,
    required this.waitForPayment,
    required this.onOpenLink,
  });

  @override
  State<_StripeCheckoutQrDialog> createState() =>
      _StripeCheckoutQrDialogState();
}

class _StripeCheckoutQrDialogState extends State<_StripeCheckoutQrDialog> {
  bool _openingLink = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _waitForPayment();
  }

  void _close(bool paid) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(paid);
  }

  Future<void> _waitForPayment() async {
    try {
      final paid = await widget.waitForPayment();
      _close(paid);
    } catch (_) {
      _close(false);
    }
  }

  Future<void> _openLink() async {
    if (_openingLink) return;
    setState(() => _openingLink = true);
    try {
      await widget.onOpenLink();
    } finally {
      if (mounted) setState(() => _openingLink = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Scan to Pay'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Customer scans this QR with phone camera and pays in Stripe Checkout.',
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Center(
                child: QrImageView(
                  data: widget.checkoutUrl,
                  size: 220,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Colors.black,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Apple Pay shows automatically on eligible iPhones.',
              style: TextStyle(
                color: Color(0xFF334155),
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => _close(false), child: const Text('Cancel')),
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: widget.checkoutUrl));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Checkout link copied')),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Copy Link'),
        ),
        ElevatedButton(
          onPressed: _openingLink ? null : _openLink,
          child: _openingLink
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Open Link'),
        ),
      ],
    );
  }
}

class _TimedProgressConfirmDialogState
    extends State<_TimedProgressConfirmDialog> {
  double _progress = 0;
  bool _done = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 120), (timer) {
      if (!mounted) return;
      final next = (_progress + 0.05).clamp(0.0, 1.0);
      if (next >= 1.0) {
        timer.cancel();
        setState(() {
          _progress = 1.0;
          _done = true;
        });
        return;
      }
      setState(() => _progress = next);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _done,
      child: AlertDialog(
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_done) ...[
              Text(widget.progressLabel),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: _progress,
                minHeight: 8,
                backgroundColor: const Color(0xFFFFE6C4),
                color: const Color(0xFFF68B2E),
                borderRadius: BorderRadius.circular(999),
              ),
              const SizedBox(height: 8),
              Text(
                '${(_progress * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  color: Color(0xFF9A3412),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Icon(
                    widget.doneIcon,
                    color: const Color(0xFF16A34A),
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.doneLabel,
                      style: const TextStyle(
                        color: Color(0xFF166534),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        actions: [
          if (!_done)
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Abort'),
            ),
          if (_done)
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Abort'),
            ),
          if (_done)
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(widget.actionLabel),
            ),
        ],
      ),
    );
  }
}

class _AiraloCountryOption {
  final String code;
  final String name;

  const _AiraloCountryOption({required this.code, required this.name});
}

class _StripeTerminalReader {
  final String id;
  final String? label;
  final String? deviceType;
  final String? serialNumber;
  final String? status;
  final String? location;
  final String? actionStatus;
  final String? actionType;

  const _StripeTerminalReader({
    required this.id,
    required this.label,
    required this.deviceType,
    required this.serialNumber,
    required this.status,
    required this.location,
    required this.actionStatus,
    required this.actionType,
  });

  factory _StripeTerminalReader.fromJson(Map<String, dynamic> raw) {
    return _StripeTerminalReader(
      id: (_esimPickString(raw, const <String>['id', 'reader_id']) ?? '')
          .trim(),
      label: _esimPickString(raw, const <String>['label', 'name', 'nickname']),
      deviceType: _esimPickString(raw, const <String>[
        'deviceType',
        'device_type',
      ]),
      serialNumber: _esimPickString(raw, const <String>[
        'serialNumber',
        'serial_number',
      ]),
      status: _esimPickString(raw, const <String>['status']),
      location: _esimPickString(raw, const <String>[
        'location',
        'locationId',
        'location_id',
      ]),
      actionStatus: _esimPickString(raw, const <String>[
        'actionStatus',
        'action_status',
      ]),
      actionType: _esimPickString(raw, const <String>[
        'actionType',
        'action_type',
      ]),
    );
  }

  String get title {
    final v = (label ?? '').trim();
    if (v.isNotEmpty) return v;
    final serial = (serialNumber ?? '').trim();
    if (serial.isNotEmpty) return serial;
    if (id.isNotEmpty) return id;
    return 'Reader';
  }

  String get subtitle {
    final parts = <String>[];
    final dt = (deviceType ?? '').trim();
    final st = (status ?? '').trim();
    final loc = (location ?? '').trim();
    final action = (actionType ?? '').trim();
    if (dt.isNotEmpty) parts.add(dt);
    if (st.isNotEmpty) parts.add('status: $st');
    if (loc.isNotEmpty) parts.add('loc: $loc');
    if (action.isNotEmpty) parts.add('action: $action');
    if (parts.isEmpty) return 'Stripe Terminal reader';
    return parts.join(' • ');
  }
}

class _AiraloStorePackage {
  final String id;
  final String? slug;
  final String type;
  final String? title;
  final String countryName;
  final String countryCode;
  final String? operatorName;
  final String? network;
  final String? dataText;
  final int? validityDays;
  final bool isUnlimited;
  final double? price;
  final String? currency;

  const _AiraloStorePackage({
    required this.id,
    required this.slug,
    required this.type,
    required this.title,
    required this.countryName,
    required this.countryCode,
    required this.operatorName,
    required this.network,
    required this.dataText,
    required this.validityDays,
    required this.isUnlimited,
    required this.price,
    required this.currency,
  });

  factory _AiraloStorePackage.fromJson(Map<String, dynamic> raw) {
    final amount = _esimPickString(raw, const <String>['amount']);
    final unit = _esimPickString(raw, const <String>['unit']);
    final amountUnit = <String>[
      if (amount != null) amount,
      if (unit != null) unit,
    ].where((e) => e.trim().isNotEmpty).join(' ');

    return _AiraloStorePackage(
      id:
          _esimPickString(raw, const <String>['id', 'package_id', 'slug']) ??
          '',
      slug: _esimPickString(raw, const <String>['slug', 'package_slug']),
      type: _esimPickString(raw, const <String>['type']) ?? 'local',
      title: _esimPickString(raw, const <String>[
        'title',
        'display_title',
        'name',
        'slug',
      ]),
      countryName:
          _esimPickString(raw, const <String>['country', 'title', 'name']) ??
          'Unknown',
      countryCode:
          _esimPickString(raw, const <String>['country_code', 'code']) ?? '--',
      operatorName: _esimPickString(raw, const <String>[
        'operator_title',
        'operator',
        'name',
      ]),
      network: _esimPickString(raw, const <String>['network']),
      dataText:
          _esimPickString(raw, const <String>['data']) ??
          (amountUnit.isEmpty ? null : amountUnit) ??
          _esimPickString(raw, const <String>['short_info']),
      validityDays: _esimPickInt(raw, const <String>['day', 'days']),
      isUnlimited: _esimPickBool(raw, const <String>[
        'is_unlimited',
        'unlimited',
      ]),
      price: _esimPickDouble(raw, const <String>[
        'price',
        'retail_price',
        'net_price',
      ]),
      currency: _esimPickString(raw, const <String>['currency']),
    );
  }

  String get operatorLabel =>
      operatorName == null || operatorName!.trim().isEmpty
      ? 'Airalo'
      : operatorName!.trim();

  String get dataLabel => dataText == null || dataText!.trim().isEmpty
      ? 'Data n/a'
      : dataText!.trim();

  String get validityLabel {
    if (isUnlimited) return 'Unlimited';
    if (validityDays == null || validityDays! <= 0) return 'Duration n/a';
    return '${validityDays!} day(s)';
  }

  String get typeLabel => type.trim().isEmpty ? 'local' : type.trim();

  String get currencyCodeLabel {
    final cc = (currency ?? 'USD').trim().toUpperCase();
    return cc.isEmpty ? 'USD' : cc;
  }

  String get priceAmountLabel {
    if (price == null) return 'N/A';
    return '\$${price!.toStringAsFixed(2)}';
  }

  String get priceLabel {
    if (price == null) return 'N/A';
    return '$priceAmountLabel $currencyCodeLabel';
  }
}

class _AiraloOrderSummary {
  final String id;
  final String? status;
  final String? packageId;
  final String? simIccid;
  final String? lpa;
  final String? matchingId;
  final String? directInstallUrl;
  final String? qrCodeUrl;
  final double? totalPrice;
  final String? currency;

  const _AiraloOrderSummary({
    required this.id,
    required this.status,
    required this.packageId,
    required this.simIccid,
    required this.lpa,
    required this.matchingId,
    required this.directInstallUrl,
    required this.qrCodeUrl,
    required this.totalPrice,
    required this.currency,
  });

  factory _AiraloOrderSummary.fromResponse(Map<String, dynamic> root) {
    final data = _esimFlatten(_esimAsMap(root['data']) ?? root);
    final sims = _esimAsList(data['sims']);
    final firstSim = sims.isEmpty
        ? null
        : _esimFlatten(_esimAsMap(sims[0]) ?? const <String, dynamic>{});
    final qrInstall = _esimAsMap(data['qrcode_installation']);
    final manualInstall = _esimAsMap(data['manual_installation']);
    final guides = _esimAsMap(data['installation_guides']);
    final viaQr = _esimAsMap(guides?['installation_via_qr_code']);

    return _AiraloOrderSummary(
      id:
          _esimPickString(data, const <String>['id', 'code']) ??
          'unknown-order',
      status: _esimPickString(data, const <String>['status']),
      packageId: _esimPickString(data, const <String>['package_id', 'package']),
      simIccid: _esimPickString(firstSim, const <String>[
        'iccid',
        'sim_iccid',
        'id',
        'sim_id',
      ]),
      lpa:
          _esimPickString(firstSim, const <String>['lpa']) ??
          _esimPickString(manualInstall, const <String>['lpa']),
      matchingId:
          _esimPickString(firstSim, const <String>['matching_id']) ??
          _esimPickString(manualInstall, const <String>['matching_id']),
      directInstallUrl:
          _esimPickString(firstSim, const <String>[
            'direct_apple_installation_url',
          ]) ??
          _esimPickString(qrInstall, const <String>[
            'direct_apple_installation_url',
            'qr_code_url',
          ]) ??
          _esimPickString(viaQr, const <String>[
            'direct_apple_installation_url',
            'qr_code_url',
          ]),
      qrCodeUrl:
          _esimPickString(firstSim, const <String>[
            'qrcode_url',
            'qr_code_url',
          ]) ??
          _esimPickString(qrInstall, const <String>[
            'qrcode_url',
            'qr_code_url',
          ]) ??
          _esimPickString(viaQr, const <String>['qrcode_url', 'qr_code_url']),
      totalPrice: _esimPickDouble(data, const <String>['total_price', 'price']),
      currency: _esimPickString(data, const <String>['currency']),
    );
  }

  factory _AiraloOrderSummary.fromJson(Map<String, dynamic> raw) {
    return _AiraloOrderSummary(
      id: (_esimPickString(raw, const <String>['id']) ?? 'unknown-order')
          .trim(),
      status: _esimPickString(raw, const <String>['status']),
      packageId: _esimPickString(raw, const <String>[
        'packageId',
        'package_id',
        'package',
      ]),
      simIccid: _esimPickString(raw, const <String>[
        'simIccid',
        'sim_iccid',
        'iccid',
      ]),
      lpa: _esimPickString(raw, const <String>['lpa']),
      matchingId: _esimPickString(raw, const <String>[
        'matchingId',
        'matching_id',
      ]),
      directInstallUrl: _esimPickString(raw, const <String>[
        'directInstallUrl',
        'direct_install_url',
        'direct_apple_installation_url',
      ]),
      qrCodeUrl: _esimPickString(raw, const <String>[
        'qrCodeUrl',
        'qr_code_url',
        'qrcode_url',
      ]),
      totalPrice: _esimPickDouble(raw, const <String>[
        'totalPrice',
        'total_price',
        'price',
      ]),
      currency: _esimPickString(raw, const <String>['currency']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'status': status,
      'packageId': packageId,
      'simIccid': simIccid,
      'lpa': lpa,
      'matchingId': matchingId,
      'directInstallUrl': directInstallUrl,
      'qrCodeUrl': qrCodeUrl,
      'totalPrice': totalPrice,
      'currency': currency,
    };
  }

  String get statusLabel =>
      status == null || status!.trim().isEmpty ? 'n/a' : status!.trim();

  String? get totalPriceLabel {
    if (totalPrice == null) return null;
    final cc = (currency ?? 'USD').trim().toUpperCase();
    return '\$${totalPrice!.toStringAsFixed(2)} $cc';
  }
}

class _EsimOrderHistoryItem {
  final _AiraloOrderSummary order;
  final Map<String, dynamic>? instructions;
  final String packageTitle;
  final String countryCode;
  final int quantity;
  final String? paymentLabel;
  final DateTime createdAt;
  final double? fallbackTotal;
  final String fallbackCurrency;

  const _EsimOrderHistoryItem({
    required this.order,
    required this.instructions,
    required this.packageTitle,
    required this.countryCode,
    required this.quantity,
    required this.paymentLabel,
    required this.createdAt,
    required this.fallbackTotal,
    required this.fallbackCurrency,
  });

  factory _EsimOrderHistoryItem.fromJson(Map<String, dynamic> raw) {
    final createdRaw = _esimPickString(raw, const <String>[
      'createdAt',
      'created_at',
    ]);
    final createdAt =
        DateTime.tryParse(createdRaw ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0).toLocal();
    return _EsimOrderHistoryItem(
      order: _AiraloOrderSummary.fromJson(
        _esimAsMap(raw['order']) ?? const <String, dynamic>{},
      ),
      instructions: _esimAsMap(raw['instructions']),
      packageTitle:
          _esimPickString(raw, const <String>[
            'packageTitle',
            'package_title',
          ]) ??
          'eSIM Package',
      countryCode:
          (_esimPickString(raw, const <String>[
                    'countryCode',
                    'country_code',
                  ]) ??
                  '--')
              .trim()
              .toUpperCase(),
      quantity: _esimPickInt(raw, const <String>['quantity']) ?? 1,
      paymentLabel: _esimPickString(raw, const <String>[
        'paymentLabel',
        'payment_label',
      ]),
      createdAt: createdAt,
      fallbackTotal: _esimPickDouble(raw, const <String>[
        'fallbackTotal',
        'fallback_total',
      ]),
      fallbackCurrency:
          _esimPickString(raw, const <String>[
            'fallbackCurrency',
            'fallback_currency',
            'currency',
          ]) ??
          'USD',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'order': order.toJson(),
      'instructions': instructions,
      'packageTitle': packageTitle,
      'countryCode': countryCode,
      'quantity': quantity,
      'paymentLabel': paymentLabel,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'fallbackTotal': fallbackTotal,
      'fallbackCurrency': fallbackCurrency,
    };
  }

  String? get totalLabel {
    final orderValue = order.totalPriceLabel;
    if (orderValue != null && orderValue.trim().isNotEmpty) return orderValue;
    if (fallbackTotal == null) return null;
    final cc = fallbackCurrency.trim().isEmpty
        ? 'USD'
        : fallbackCurrency.trim().toUpperCase();
    return '\$${fallbackTotal!.toStringAsFixed(2)} $cc';
  }
}

class _EsimApiException implements Exception {
  final String message;
  const _EsimApiException(this.message);
}

Map<String, dynamic> _esimFlatten(Map<String, dynamic> raw) {
  final attrs = _esimAsMap(raw['attributes']);
  if (attrs == null) return raw;
  return <String, dynamic>{...attrs, ...raw};
}

Map<String, dynamic>? _esimAsMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

List<dynamic> _esimAsList(dynamic value) {
  if (value is List) return value;
  return const <dynamic>[];
}

String? _esimPickString(Map<String, dynamic>? map, List<String> keys) {
  if (map == null) return null;
  for (final key in keys) {
    if (!map.containsKey(key)) continue;
    final value = map[key];
    if (value == null) continue;
    final text = value.toString().trim();
    if (text.isNotEmpty) return text;
  }
  return null;
}

int? _esimPickInt(Map<String, dynamic>? map, List<String> keys) {
  final raw = _esimPickString(map, keys);
  if (raw == null) return null;
  return int.tryParse(raw);
}

double? _esimPickDouble(Map<String, dynamic>? map, List<String> keys) {
  final raw = _esimPickString(map, keys);
  if (raw == null) return null;
  return double.tryParse(raw);
}

bool _esimPickBool(Map<String, dynamic>? map, List<String> keys) {
  final raw = _esimPickString(map, keys)?.toLowerCase();
  if (raw == null) return false;
  return raw == 'true' || raw == '1' || raw == 'yes';
}

Widget _countryFlagImage(
  String countryCode, {
  required double width,
  required double height,
  double radius = 5,
  double emojiSize = 16,
}) {
  final cc = countryCode.trim().toUpperCase();
  final emoji = _flagEmoji(cc);
  if (cc.length != 2 || !RegExp(r'^[A-Z]{2}$').hasMatch(cc)) {
    return Text(emoji, style: TextStyle(fontSize: emojiSize));
  }

  final imageUrl = 'https://flagcdn.com/w80/${cc.toLowerCase()}.png';
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: width,
          height: height,
          child: Center(
            child: Text(emoji, style: TextStyle(fontSize: emojiSize)),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return SizedBox(
          width: width,
          height: height,
          child: Center(
            child: Text(emoji, style: TextStyle(fontSize: emojiSize)),
          ),
        );
      },
    ),
  );
}

String _flagEmoji(String countryCode) {
  final cc = countryCode.trim().toUpperCase();
  if (cc.length != 2) return '🌐';
  final a = cc.codeUnitAt(0);
  final b = cc.codeUnitAt(1);
  if (a < 65 || a > 90 || b < 65 || b > 90) return '🌐';
  return String.fromCharCode(a + 127397) + String.fromCharCode(b + 127397);
}
