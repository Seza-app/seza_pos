part of 'app_modules.dart';

enum _PosSalePaymentMethod { cash, card, moncash, natcash }

class ResellerPOSScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String accessCode;
  final String token;
  final String sessionToken;
  final bool canTransfer;
  final Map<String, bool> serviceAccess;

  const ResellerPOSScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    required this.accessCode,
    required this.token,
    String? sessionToken,
    required this.canTransfer,
    required this.serviceAccess,
  }) : sessionToken = sessionToken ?? token;

  @override
  State<ResellerPOSScreen> createState() => _ResellerPOSScreenState();
}

class _ResellerPOSScreenState extends State<ResellerPOSScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final String apiBase = SezaBackendConfig.apiBase;

  late final SezaApiClient _api = SezaApiClient(
    baseUrl: apiBase,
    sessionToken: widget.sessionToken,
    resellerId: widget.resellerId,
    defaultTimeout: const Duration(seconds: 20),
  );

  static const Color bg = Color(0xFF020617);
  static const Color card = Color(0xFF0B1220);
  static const Color stroke = Color(0xFF1E293B);
  static const Color ink = Color(0xFFE5E7EB);
  static const Color muted = Color(0xFF94A3B8);
  static const Color muted2 = Color(0xFF64748B);
  static const Color primary = Color(0xFF10A5FF);
  static const Color moncashOrange = Color(0xFFF97316);
  static const Color orange2 = Color(0xFFFB923C);
  static const double _externalWalletPlatformFeeRate = 0.02;
  // Fallback only; live rate is fetched from backend on Stripe checkout.
  // TODO(backend): expose /api/fx/htg-usd returning current market rate.
  static const double _stripeCheckoutFxHtgPerUsdFallback = 130;
  static const double _stripeCheckoutMinUsd = 0.5;
  double _stripeCheckoutFxHtgPerUsd = _stripeCheckoutFxHtgPerUsdFallback;
  DateTime? _stripeFxFetchedAt;

  static const Color sheet = Color(0xFFF8FAFC);
  static const Color sheetBorder = Color(0xFFE2E8F0);
  static const Color sheetInk = Color(0xFF0F172A);

  static const String _logoAsset = 'assets/seza_logo.png';

  // ✅ “a little bold” everywhere
  static const TextStyle posTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.18,
  );
  static const TextStyle posText = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.18,
  );
  static const TextStyle posSmall = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.14,
  );
  static const TextStyle posTiny = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.12,
  );

  late TabController _tabs;

  Map<String, String>? _lastReceipt;
  bool _lockShowing = false;

  bool _loadingDash = false;
  String? _dashError;
  double _balanceHTG = 0;
  double _totalProfitHTG = 0;
  List<dynamic> _recent = [];
  String? _businessName;

  final _topupFormKey = GlobalKey<FormState>();
  final _phone8Controller = TextEditingController();
  final _amountController = TextEditingController();
  final _dataFormKey = GlobalKey<FormState>();
  final _dataPhone8Controller = TextEditingController();
  final _dataAmountController = TextEditingController();

  bool _detecting = false;
  bool _sendingTopup = false;
  bool _detectingData = false;
  bool _sendingData = false;
  bool _paymentFlowBusy = false;
  bool _showDataSendOverlay = false;
  bool _dataSendOverlayProcessing = false;
  bool _dataSendOverlaySuccess = false;
  String _dataSendOverlayTitle = '';
  String _dataSendOverlayMessage = '';

  String? _operatorName;
  int? _operatorId;
  double? _minAmount;
  String? _dataOperatorName;
  int? _dataOperatorId;
  double? _dataMinAmount;

  String? _topupError;
  String? _topupOk;
  String? _dataError;
  String? _dataOk;
  String? _dataPlansError;
  List<double> _dataPlans = [];
  List<Map<String, dynamic>> _dataPlanOptions = [];
  Map<String, Map<String, dynamic>> _dataProviderMeta = {};
  bool _loadingDataPlans = false;
  String _dataProviderFilter = 'ding';
  String? _dataSelectedProvider;
  String? _dataSelectedSizeLabel;

  Timer? _debounce;
  String? _lastNetworkLookupMsisdn;
  Timer? _dataDebounce;
  String? _lastDataNetworkLookupMsisdn;

  final _externalAmountController = TextEditingController();
  final _externalCustomerController = TextEditingController();
  final _externalReferenceController = TextEditingController();
  final _externalNotesController = TextEditingController();
  bool _moncashLoading = false;
  bool _recordingExternalPayment = false;
  bool _overlayBubbleRunning = false;
  String _externalTransactionType = 'external_payment';
  StreamSubscription<SezaOverlayReceiptEvent>? _overlayReceiptSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs = TabController(length: 3, vsync: this);
    _loadDashboard();
    if (defaultTargetPlatform == TargetPlatform.android) {
      _overlayReceiptSub = SezaOverlayReceiptService.events.listen(
        _handleOverlayReceiptEvent,
        onError: (_) {},
      );
    }

    _phone8Controller.addListener(_scheduleAutoNetworkLookup);
    _dataPhone8Controller.addListener(_scheduleAutoDataNetworkLookup);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tabs.length != 3) {
      _tabs.dispose();
      _tabs = TabController(length: 3, vsync: this);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.dispose();
    _overlayReceiptSub?.cancel();
    _debounce?.cancel();
    _dataDebounce?.cancel();
    _phone8Controller.dispose();
    _amountController.dispose();
    _dataPhone8Controller.dispose();
    _dataAmountController.dispose();
    _externalAmountController.dispose();
    _externalCustomerController.dispose();
    _externalReferenceController.dispose();
    _externalNotesController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      if (!mounted) return;
      if (_lockShowing) return;

      final hasPin = await AppLock.hasPin();
      if (!mounted) return;
      if (!hasPin) return;

      _lockShowing = true;
      final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const LockScreen(),
        ),
      );
      _lockShowing = false;

      if (ok != true && mounted) _logout();
    }
  }

  InputDecoration _inputDeco(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted2, fontWeight: FontWeight.w800),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFF0A1020),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primary, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEF4444)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.8),
      ),
    );
  }

  Widget _cardShell({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: stroke),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        t.toUpperCase(),
        style: posTiny.copyWith(color: muted, letterSpacing: 1.2),
      ),
    );
  }

  String _phone8Digits() =>
      _phone8Controller.text.replaceAll(RegExp(r'\D'), '');

  String _fullMsisdn() {
    final d = _phone8Digits();
    if (d.length < 8) return '509$d';
    return '509${d.substring(0, 8)}';
  }

  String _dataPhone8Digits() =>
      _dataPhone8Controller.text.replaceAll(RegExp(r'\D'), '');

  String _dataFullMsisdn() {
    final d = _dataPhone8Digits();
    if (d.length < 8) return '509$d';
    return '509${d.substring(0, 8)}';
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: posText),
        backgroundColor: const Color(0xFF0B1220),
      ),
    );
  }

  String _salePaymentLabel(_PosSalePaymentMethod method) {
    switch (method) {
      case _PosSalePaymentMethod.cash:
        return 'Cash';
      case _PosSalePaymentMethod.card:
        return 'Card';
      case _PosSalePaymentMethod.moncash:
        return 'MonCash';
      case _PosSalePaymentMethod.natcash:
        return 'Natcash';
    }
  }

  String _salePaymentValue(_PosSalePaymentMethod method) {
    switch (method) {
      case _PosSalePaymentMethod.cash:
        return 'cash';
      case _PosSalePaymentMethod.card:
        return 'card';
      case _PosSalePaymentMethod.moncash:
        return 'moncash';
      case _PosSalePaymentMethod.natcash:
        return 'natcash';
    }
  }

  double _stripeCheckoutAmountUsd(double amountHtg) {
    final usd = amountHtg / _stripeCheckoutFxHtgPerUsd;
    final bounded = usd < _stripeCheckoutMinUsd ? _stripeCheckoutMinUsd : usd;
    return double.parse(bounded.toStringAsFixed(2));
  }

  Future<void> _refreshStripeFxRate() async {
    final cached = _stripeFxFetchedAt;
    if (cached != null &&
        DateTime.now().difference(cached) < const Duration(minutes: 15)) {
      return;
    }
    try {
      final result = await _api.get(
        '/api/fx/htg-usd',
        timeout: const Duration(seconds: 6),
      );
      final rate =
          (result.body['htgPerUsd'] as num?)?.toDouble() ??
          (result.body['fxHTGPerUSD'] as num?)?.toDouble();
      if (rate != null && rate > 0 && mounted) {
        setState(() {
          _stripeCheckoutFxHtgPerUsd = rate;
          _stripeFxFetchedAt = DateTime.now();
        });
      }
    } catch (_) {
      // Keep fallback rate; UI continues with last-known good value.
    }
  }

  String _fmtUsd(double v) {
    if (v <= 0) return '\$0';
    return v % 1 == 0
        ? '\$${v.toStringAsFixed(0)}'
        : '\$${v.toStringAsFixed(2)}';
  }

  Map<String, dynamic>? _asJsonMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.cast<String, dynamic>();
    return null;
  }

  String? _pickJsonString(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      final text = (value ?? '').toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  Future<_PosSalePaymentMethod?> _pickSalePaymentMethod({
    required String saleLabel,
    required double amountHtg,
    bool includeExternalWallets = false,
  }) async {
    if (!mounted) return null;
    await _refreshStripeFxRate();
    if (!mounted) return null;
    final approxUsd = _stripeCheckoutAmountUsd(amountHtg);
    final amountText = _fmtHtgChip(amountHtg);
    return showModalBottomSheet<_PosSalePaymentMethod>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        Widget paymentOption({
          required _PosSalePaymentMethod method,
          required IconData icon,
          required String title,
          required String subtitle,
          Color iconBg = const Color(0xFFE0F2FE),
          Color iconColor = const Color(0xFF0369A1),
        }) {
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.of(sheetContext).pop(method),
            child: Ink(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: posSmall.copyWith(
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: posTiny.copyWith(
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Paiement $saleLabel',
                  style: posTitle.copyWith(color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Montant: $amountText',
                  style: posSmall.copyWith(color: const Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                paymentOption(
                  method: _PosSalePaymentMethod.card,
                  icon: Icons.credit_card_rounded,
                  title: 'Carte / Apple Pay',
                  subtitle: 'QR Stripe Checkout (~${_fmtUsd(approxUsd)} USD)',
                ),
                const SizedBox(height: 10),
                paymentOption(
                  method: _PosSalePaymentMethod.cash,
                  icon: Icons.payments_rounded,
                  title: 'Cash',
                  subtitle: 'Encaisser puis confirmer la vente',
                ),
                if (includeExternalWallets) ...[
                  const SizedBox(height: 10),
                  paymentOption(
                    method: _PosSalePaymentMethod.moncash,
                    icon: Icons.account_balance_wallet_rounded,
                    title: 'MonCash',
                    subtitle: 'Paiement client + recu Seza + frais',
                    iconBg: const Color(0xFFFFEDD5),
                    iconColor: const Color(0xFFEA580C),
                  ),
                  const SizedBox(height: 10),
                  paymentOption(
                    method: _PosSalePaymentMethod.natcash,
                    icon: Icons.account_balance_rounded,
                    title: 'Natcash',
                    subtitle: 'Paiement client + recu Seza + monitoring',
                    iconBg: const Color(0xFFE0F2FE),
                    iconColor: const Color(0xFF0369A1),
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _runTimedSalePaymentStep({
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

  Future<void> _openStripeCheckoutUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      _toast("Impossible d'ouvrir le lien Stripe Checkout.");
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
        onOpenLink: () => _openStripeCheckoutUrl(checkoutUrl),
        waitForPayment: () =>
            _waitForStripeCheckoutCompletion(sessionId, maxAttempts: 90),
      ),
    );
    return result == true;
  }

  Future<bool> _waitForStripeCheckoutCompletion(
    String sessionId, {
    int maxAttempts = 90,
  }) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final uri = Uri.parse(
          '$apiBase/api/esim/airalo/stripe/checkout-session/${Uri.encodeComponent(sessionId)}',
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode >= 200 &&
            resp.statusCode < 300 &&
            data['ok'] != false) {
          final payload = _asJsonMap(data['data']) ?? data;
          final isPaid = _asBool(payload['isPaid']) || _asBool(payload['paid']);
          final status = (_pickJsonString(payload, const ['status']) ?? '')
              .toLowerCase();
          final paymentStatus =
              (_pickJsonString(payload, const [
                        'paymentStatus',
                        'payment_status',
                      ]) ??
                      '')
                  .toLowerCase();
          if (isPaid || paymentStatus == 'paid' || status == 'complete') {
            return true;
          }
          if (status == 'expired' ||
              status == 'canceled' ||
              status == 'cancelled') {
            return false;
          }
        }
      } catch (_) {}

      if (attempt < maxAttempts - 1) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    return false;
  }

  Future<bool> _runStripeCheckoutPaymentForSale({
    required String saleLabel,
    required double amountHtg,
    required String msisdn,
  }) async {
    try {
      await _refreshStripeFxRate();
      final amountUsd = _stripeCheckoutAmountUsd(amountHtg);
      final resp = await http
          .post(
            Uri.parse('$apiBase/api/esim/airalo/stripe/checkout-session'),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              'packageId': 'pos_${saleLabel.toLowerCase()}',
              'quantity': 1,
              'amount': amountUsd,
              'currency': 'USD',
              'packageName': '$saleLabel ${_fmtHtgChip(amountHtg)}',
              'countryCode': 'HT',
              'email': null,
              'phone': msisdn,
            }),
          )
          .timeout(const Duration(seconds: 35));
      final data = await _readJson(resp);
      if (resp.statusCode < 200 ||
          resp.statusCode >= 300 ||
          data['ok'] == false) {
        _toast(
          (data['error'] ?? data['message'] ?? 'Stripe indisponible.')
              .toString(),
        );
        return false;
      }
      final payload = _asJsonMap(data['data']) ?? data;
      final sessionId = _pickJsonString(payload, const [
        'sessionId',
        'session_id',
        'id',
      ]);
      final checkoutUrl = _pickJsonString(payload, const [
        'checkoutUrl',
        'checkout_url',
        'url',
        'session_url',
      ]);
      if (sessionId == null || sessionId.isEmpty) {
        _toast('Session Stripe invalide (sessionId manquant).');
        return false;
      }
      if (checkoutUrl == null || checkoutUrl.isEmpty) {
        _toast('Session Stripe invalide (checkoutUrl manquant).');
        return false;
      }

      final paid = await _showStripeCheckoutQrAndWait(
        sessionId: sessionId,
        checkoutUrl: checkoutUrl,
      );
      if (!paid) _toast('Paiement carte non complété.');
      return paid;
    } catch (_) {
      _toast('Erreur Stripe Checkout.');
      return false;
    }
  }

  Future<bool> _recordExternalPaymentForSale({
    required _PosSalePaymentMethod method,
    required String saleLabel,
    required double amountHtg,
    required String customerPhone,
  }) async {
    final rail = _salePaymentValue(method);
    final referenceController = TextEditingController();
    final customerController = TextEditingController(text: customerPhone);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: const Color(0xFFF8FAFC),
            title: Text(
              'Confirm ${_salePaymentLabel(method)} Payment',
              style: posTitle.copyWith(color: const Color(0xFF0F172A)),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_fmtHtgChip(amountHtg)} • $saleLabel',
                  style: posSmall.copyWith(color: const Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: customerController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Customer / phone',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: referenceController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Reference ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Customer pays in ${_salePaymentLabel(method)}. Seza records the reference, deducts the platform fee, prints the receipt, and monitors the sale.',
                  style: posTiny.copyWith(color: const Color(0xFF64748B)),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (referenceController.text.trim().isEmpty) return;
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Record Payment'),
              ),
            ],
          );
        },
      );
      if (confirmed != true) return false;

      final reference = referenceController.text.trim();
      final payer = customerController.text.trim();
      final idempotencyKey = SezaApiClient.newIdempotencyKey();
      final payload = <String, dynamic>{
        'resellerId': widget.resellerId,
        'agentName': widget.agentName,
        'paymentMethod': rail,
        'amountHTG': amountHtg,
        'customerPhone': payer,
        'referenceId': reference,
        'saleType': saleLabel.toLowerCase(),
        'feeRate': _externalWalletPlatformFeeRate,
        'idempotencyKey': idempotencyKey,
      };
      final endpoints = <String>[
        '/api/pos/external-payments/record',
        '/api/reseller/external-payments',
        '/api/ledger/external-payment',
      ];
      Map<String, dynamic>? data;
      String? lastErr;
      try {
        final result = await _api.postOnce(
          endpoints: endpoints,
          body: payload,
          idempotencyKey: idempotencyKey,
        );
        data = result.body;
      } on SezaApiException catch (e) {
        lastErr = e.message;
      }
      if (data == null) {
        _toast(lastErr ?? 'Paiement externe non enregistre dans Seza.');
        return false;
      }
      final nextBalance = _pickNum(data, const [
        'walletBalanceHTG',
        'balanceHTG',
        'vendorWalletBalanceHTG',
      ]);
      if (nextBalance != null && mounted) {
        setState(() => _balanceHTG = nextBalance);
      }
      return true;
    } on TimeoutException {
      _toast('Timeout enregistrement paiement externe.');
      return false;
    } catch (_) {
      _toast('Erreur reseau paiement externe.');
      return false;
    } finally {
      referenceController.dispose();
      customerController.dispose();
    }
  }

  void _scheduleAutoNetworkLookup() {
    _debounce?.cancel();
    final digits = _phone8Digits();
    if (digits.length < 8) {
      if (_operatorId != null || _operatorName != null || _minAmount != null) {
        setState(() {
          _operatorName = null;
          _operatorId = null;
          _minAmount = null;
        });
      }
      if (digits.isEmpty) _lastNetworkLookupMsisdn = null;
      return;
    }

    final msisdn = _fullMsisdn();
    if (msisdn == _lastNetworkLookupMsisdn && _operatorId != null) return;

    _debounce = Timer(const Duration(milliseconds: 520), () async {
      if (!mounted || _detecting) return;
      if (_phone8Digits().length < 8) return;
      await _detectNetwork(silentError: true);
    });
  }

  void _scheduleAutoDataNetworkLookup() {
    _dataDebounce?.cancel();
    final digits = _dataPhone8Digits();
    if (digits.length < 8) {
      if (_dataOperatorId != null ||
          _dataOperatorName != null ||
          _dataMinAmount != null ||
          _dataProviderFilter != 'ding' ||
          _dataSelectedProvider != null ||
          _dataSelectedSizeLabel != null ||
          _dataAmountController.text.trim().isNotEmpty ||
          _dataPlanOptions.isNotEmpty ||
          _dataProviderMeta.isNotEmpty ||
          _dataPlans.isNotEmpty ||
          _dataPlansError != null ||
          _dataError != null ||
          _dataOk != null) {
        setState(() {
          _dataOperatorName = null;
          _dataOperatorId = null;
          _dataMinAmount = null;
          _dataProviderFilter = 'ding';
          _dataSelectedProvider = null;
          _dataSelectedSizeLabel = null;
          _dataAmountController.clear();
          _dataPlanOptions = [];
          _dataProviderMeta = {};
          _dataPlans = [];
          _dataPlansError = null;
          _dataError = null;
          _dataOk = null;
        });
      }
      if (digits.isEmpty) _lastDataNetworkLookupMsisdn = null;
      return;
    }

    final msisdnNow = _dataFullMsisdn();
    if (msisdnNow == _lastDataNetworkLookupMsisdn && _dataOperatorId != null) {
      return;
    }

    _dataDebounce = Timer(const Duration(milliseconds: 520), () async {
      if (!mounted) return;
      if (_dataPhone8Digits().length < 8) return;
      final msisdn = _dataFullMsisdn();
      if (msisdn != _lastDataNetworkLookupMsisdn &&
          (_dataAmountController.text.trim().isNotEmpty ||
              _dataSelectedProvider != null ||
              _dataSelectedSizeLabel != null ||
              _dataError != null ||
              _dataOk != null)) {
        setState(() {
          _dataAmountController.clear();
          _dataSelectedProvider = null;
          _dataSelectedSizeLabel = null;
          _dataError = null;
          _dataOk = null;
        });
      }

      // Always fetch plans after number entry, even if auto-detect fails.
      await _loadDataPlans(
        msisdn: msisdn,
        operatorId: _dataOperatorId,
        silentError: true,
      );

      if (_detectingData) return;
      await _detectDataNetwork(silentError: true);
    });
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Réponse JSON invalide (map attendue).'};
    } catch (_) {
      final snippet = resp.body.length > 140
          ? resp.body.substring(0, 140)
          : resp.body;
      return {
        'ok': false,
        'error': 'Réponse non-JSON du serveur (${resp.statusCode}): $snippet',
      };
    }
  }

  Future<void> _logout() async {
    await SezaOsRuntime.instance.unbindAuthenticatedSession();
    await AuthSessionStore.clear();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  void _goToServices() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceMenuScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          accessCode: widget.accessCode,
          token: widget.token,
          canTransfer: widget.canTransfer,
          serviceAccess: widget.serviceAccess,
          walletBalanceHTG: _balanceHTG,
        ),
      ),
    );
  }

  Future<void> _confirmExitToServices() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: card,
          title: const Text('Quitter Topup ?', style: TextStyle(color: ink)),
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
    _goToServices();
  }

  Future<void> _openBusinessProfile() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => ResellerProfileScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final bn = (result['business_name'] ?? '').toString().trim();
    setState(() => _businessName = bn.isEmpty ? null : bn);
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loadingDash = true;
      _dashError = null;
    });

    try {
      final uri = Uri.parse(
        '$apiBase/api/reseller/dashboard?resellerId=${Uri.encodeComponent(widget.resellerId)}'
        '&agentName=${Uri.encodeComponent(widget.agentName)}'
        '&includeMoncashHistory=0',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 20));
      final data = await _readJson(resp);

      if (resp.statusCode != 200) {
        setState(
          () => _dashError = data['error'] ?? 'Erreur chargement dashboard.',
        );
        return;
      }

      final recentRaw =
          data['recent'] ??
          data['recentTopups'] ??
          data['topups'] ??
          data['transactions'] ??
          data['history'];
      final recentList = (recentRaw is List) ? recentRaw : const [];
      final recentWithoutMoncash = recentList
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .where((tx) {
            final kind = _txUpper(tx['tx_kind']);
            if (kind.isNotEmpty) {
              return kind == 'TOPUP' || kind == 'EXTERNAL_PAYMENT';
            }
            final sourceTable = _txLower(tx['source_table']);
            if (sourceTable.isNotEmpty) {
              return sourceTable == 'topups' ||
                  sourceTable == 'external_payments';
            }
            final source = _txLower(tx['source']);
            final provider = _txLower(tx['provider']);
            return !source.contains('moncash_deposit') &&
                !provider.contains('moncash_deposit');
          })
          .toList();

      setState(() {
        _balanceHTG =
            (data['balanceHTG'] as num?)?.toDouble() ??
            (data['moncashBalanceHTG'] as num?)?.toDouble() ??
            0;
        _totalProfitHTG =
            (data['totalProfitHTG'] as num?)?.toDouble() ??
            (data['sumMarginHTG'] as num?)?.toDouble() ??
            0;
        _recent = recentWithoutMoncash;
      });

      try {
        final pUri = Uri.parse(
          '$apiBase/api/reseller/profile?resellerId=${Uri.encodeComponent(widget.resellerId)}',
        );
        final pResp = await http.get(pUri).timeout(const Duration(seconds: 12));
        final pData = await _readJson(pResp);
        if (pResp.statusCode == 200) {
          final p = (pData['profile'] ?? {}) as Map<String, dynamic>;
          final bn = (p['business_name'] ?? '').toString().trim();
          if (mounted) {
            setState(() => _businessName = bn.isEmpty ? null : bn);
          }
        }
      } catch (_) {}
    } on TimeoutException {
      setState(() => _dashError = 'Timeout dashboard. Réessayez.');
    } catch (_) {
      setState(() => _dashError = 'Erreur réseau.');
    } finally {
      if (mounted) setState(() => _loadingDash = false);
    }
  }

  Future<void> _detectNetwork({bool silentError = false}) async {
    final msisdn = _fullMsisdn();
    if (msisdn.length < 11) return;

    setState(() {
      _detecting = true;
      _topupOk = null;
      if (!silentError) _topupError = null;
    });

    try {
      _lastNetworkLookupMsisdn = msisdn;
      final uri = Uri.parse(
        '$apiBase/api/network/ht?msisdn=${Uri.encodeComponent(msisdn)}',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 20));
      final data = await _readJson(resp);

      if (resp.statusCode != 200) {
        setState(() {
          _operatorName = null;
          _operatorId = null;
          _minAmount = null;
          if (!silentError) {
            _topupError = data['error'] ?? 'Erreur détection réseau.';
          }
        });
        if (!silentError) await FeedbackFX.fail();
        return;
      }

      setState(() {
        _operatorName = data['operatorName']?.toString();
        _operatorId = (data['operatorId'] as num?)?.toInt();
        _minAmount = (data['minAmount'] as num?)?.toDouble();
        _topupError = null;
      });
      if (!silentError) await FeedbackFX.success();
    } on TimeoutException {
      if (!silentError) {
        setState(() => _topupError = 'Timeout détection réseau.');
        await FeedbackFX.fail();
      }
    } catch (_) {
      if (!silentError) {
        setState(() => _topupError = 'Erreur réseau pour la détection.');
        await FeedbackFX.fail();
      }
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  Future<void> _detectDataNetwork({bool silentError = false}) async {
    final msisdn = _dataFullMsisdn();
    if (msisdn.length < 11) return;

    setState(() {
      _detectingData = true;
      _dataOk = null;
      if (!silentError) _dataError = null;
    });

    try {
      _lastDataNetworkLookupMsisdn = msisdn;
      final uri = Uri.parse(
        '$apiBase/api/network/ht?msisdn=${Uri.encodeComponent(msisdn)}',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 20));
      final data = await _readJson(resp);

      if (resp.statusCode != 200) {
        setState(() {
          _dataOperatorName = null;
          _dataOperatorId = null;
          _dataMinAmount = null;
          if (!silentError) {
            _dataError = data['error'] ?? 'Erreur détection réseau.';
          }
        });
        if (!silentError) await FeedbackFX.fail();
        await _loadDataPlans(
          msisdn: msisdn,
          operatorId: null,
          silentError: true,
        );
        return;
      }

      setState(() {
        _dataOperatorName = data['operatorName']?.toString();
        _dataOperatorId = (data['operatorId'] as num?)?.toInt();
        _dataMinAmount = (data['minAmount'] as num?)?.toDouble();
        _dataError = null;
        _dataSelectedProvider = null;
        _dataSelectedSizeLabel = null;
      });
      await _loadDataPlans(
        msisdn: msisdn,
        operatorId: _dataOperatorId,
        silentError: true,
      );
      if (!silentError) await FeedbackFX.success();
    } on TimeoutException {
      await _loadDataPlans(msisdn: msisdn, operatorId: null, silentError: true);
      if (!silentError) {
        setState(() => _dataError = 'Timeout détection réseau.');
        await FeedbackFX.fail();
      }
    } catch (_) {
      await _loadDataPlans(msisdn: msisdn, operatorId: null, silentError: true);
      if (!silentError) {
        setState(() => _dataError = 'Erreur réseau pour la détection.');
        await FeedbackFX.fail();
      }
    } finally {
      if (mounted) setState(() => _detectingData = false);
    }
  }

  double? _planNum(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse((v ?? '').toString());
  }

  String? _planText(dynamic v) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? null : s;
  }

  String _normalizeProviderKey(dynamic raw, {String fallback = 'all'}) {
    final s = (raw ?? '').toString().trim().toLowerCase();
    if (s == 'reloadly' || s == 'ding') return s;
    return fallback;
  }

  List<String> _collectPlanTextValues(dynamic value, {int depth = 0}) {
    if (depth > 5 || value == null) return const [];

    if (value is String) {
      final s = value.trim();
      return s.isEmpty ? const [] : <String>[s];
    }
    if (value is num || value is bool) {
      return <String>[value.toString()];
    }
    if (value is Map) {
      final out = <String>[];
      for (final v in value.values) {
        out.addAll(_collectPlanTextValues(v, depth: depth + 1));
      }
      return out;
    }
    if (value is Iterable) {
      final out = <String>[];
      for (final v in value) {
        out.addAll(_collectPlanTextValues(v, depth: depth + 1));
      }
      return out;
    }

    final s = value.toString().trim();
    return s.isEmpty ? const [] : <String>[s];
  }

  double? _convertDataToMb(double amount, String unitRaw) {
    if (amount <= 0) return null;
    final u = unitRaw.trim().toUpperCase();
    if (u.isEmpty) return null;
    if (u == 'MB' || u == 'MO' || u == 'M') return amount;
    if (u == 'GB' || u == 'GO' || u == 'G') return amount * 1024;
    if (u == 'TB' || u == 'TO' || u == 'T') return amount * 1024 * 1024;
    if (u == 'KB' || u == 'KO' || u == 'K') return amount / 1024;
    return null;
  }

  double? _dataMeasureMbFromStructured(dynamic value, {int depth = 0}) {
    if (depth > 5 || value == null) return null;

    if (value is Map) {
      final m = value.cast<dynamic, dynamic>();

      double? amountFromKeys(List<String> keys) {
        for (final k in keys) {
          final v = _planNum(m[k]);
          if (v != null && v > 0) return v;
        }
        return null;
      }

      String? unitFromKeys(List<String> keys) {
        for (final k in keys) {
          final t = _planText(m[k]);
          if (t != null && t.isNotEmpty) return t;
        }
        return null;
      }

      final dataAmount = amountFromKeys(const [
        'dataAmount',
        'data_amount',
        'dataMeasure',
        'data_measure',
        'bundleSize',
        'bundle_size',
        'size',
        'allowance',
        'quota',
        'volume',
        'capacity',
      ]);
      final dataUnit = unitFromKeys(const [
        'dataUnit',
        'data_unit',
        'measureUnit',
        'measure_unit',
        'sizeUnit',
        'size_unit',
        'bundleUnit',
        'bundle_unit',
        'allowanceUnit',
        'allowance_unit',
        'unit',
        'uom',
      ]);
      if (dataAmount != null && dataUnit != null) {
        final converted = _convertDataToMb(dataAmount, dataUnit);
        if (converted != null && converted > 0) return converted;
      }

      for (final entry in m.entries) {
        final key = entry.key.toString().toLowerCase();
        final numVal = _planNum(entry.value);
        if (numVal == null || numVal <= 0) continue;

        if (key.contains('datameasuremb') ||
            key.contains('bundle') && key.contains('mb') ||
            key.contains('size') && key.contains('mb')) {
          return numVal;
        }
        if (key.contains('bundle') && key.contains('gb') ||
            key.contains('size') && key.contains('gb')) {
          return numVal * 1024;
        }
        if (key.contains('bundle') && key.contains('tb') ||
            key.contains('size') && key.contains('tb')) {
          return numVal * 1024 * 1024;
        }
      }

      for (final v in m.values) {
        final nested = _dataMeasureMbFromStructured(v, depth: depth + 1);
        if (nested != null && nested > 0) return nested;
      }
      return null;
    }

    if (value is Iterable) {
      for (final v in value) {
        final nested = _dataMeasureMbFromStructured(v, depth: depth + 1);
        if (nested != null && nested > 0) return nested;
      }
      return null;
    }

    return null;
  }

  double? _dataMeasureMbFromText(String text) {
    final s = text.trim();
    if (s.isEmpty) return null;

    final matches = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(TB|GB|MB|GO|MO|KO)',
      caseSensitive: false,
    ).allMatches(s);

    double? bestMb;
    for (final m in matches) {
      final rawNum = (m.group(1) ?? '').replaceAll(',', '.');
      final n = double.tryParse(rawNum);
      final unit = (m.group(2) ?? '').toUpperCase();
      if (n == null || n <= 0 || unit.isEmpty) continue;

      double mb = n;
      if (unit == 'GB' || unit == 'GO') mb = n * 1024;
      if (unit == 'TB') mb = n * 1024 * 1024;
      if (unit == 'KO') mb = n / 1024;
      if (bestMb == null || mb > bestMb) bestMb = mb;
    }
    return bestMb;
  }

  double? _dataMeasureMbFromAny(List<dynamic> values) {
    for (final v in values) {
      final n = _planNum(v);
      if (n != null && n > 0) return n;
    }
    for (final v in values) {
      final structured = _dataMeasureMbFromStructured(v);
      if (structured != null && structured > 0) return structured;
    }
    for (final v in values) {
      for (final t in _collectPlanTextValues(v)) {
        final mb = _dataMeasureMbFromText(t);
        if (mb != null && mb > 0) return mb;
      }
    }
    return null;
  }

  String _dataSizeLabelFromMb(double mb) {
    if (mb <= 0) return '';
    if (mb >= 1024 * 1024) {
      final tb = mb / (1024 * 1024);
      return tb % 1 == 0
          ? '${tb.toStringAsFixed(0)} TB'
          : '${tb.toStringAsFixed(2)} TB';
    }
    if (mb >= 1024) {
      final gb = mb / 1024;
      return gb % 1 == 0
          ? '${gb.toStringAsFixed(0)} GB'
          : '${gb.toStringAsFixed(2)} GB';
    }
    return mb % 1 == 0
        ? '${mb.toStringAsFixed(0)} MB'
        : '${mb.toStringAsFixed(2)} MB';
  }

  int? _validityDaysFromText(String text) {
    final s = text.trim();
    if (s.isEmpty) return null;

    final patterns = <RegExp>[
      RegExp(r'validity(?:\s*days?)?\s*[:=-]?\s*(\d+)', caseSensitive: false),
      RegExp(r'duration(?:\s*days?)?\s*[:=-]?\s*(\d+)', caseSensitive: false),
      RegExp(r'expiry(?:\s*days?)?\s*[:=-]?\s*(\d+)', caseSensitive: false),
      RegExp(r'valid\s*for\s*(\d+)\s*days?', caseSensitive: false),
      RegExp(r'valable\s*(?:pour\s*)?(\d+)\s*jours?', caseSensitive: false),
      RegExp(r'(\d+)\s*jours?', caseSensitive: false),
      RegExp(r'(\d+)\s*days?', caseSensitive: false),
      RegExp(r'(\d+)\s*d\b', caseSensitive: false),
    ];

    for (final p in patterns) {
      final m = p.firstMatch(s);
      if (m == null) continue;
      final d = int.tryParse(m.group(1) ?? '');
      if (d != null && d > 0) return d;
    }

    final week = RegExp(
      r'(\d+)\s*(weeks?|semaines?)',
      caseSensitive: false,
    ).firstMatch(s);
    if (week != null) {
      final n = int.tryParse(week.group(1) ?? '');
      if (n != null && n > 0) return n * 7;
    }

    final month = RegExp(
      r'(\d+)\s*(months?|mois)',
      caseSensitive: false,
    ).firstMatch(s);
    if (month != null) {
      final n = int.tryParse(month.group(1) ?? '');
      if (n != null && n > 0) return n * 30;
    }

    final hour = RegExp(
      r'(\d+)\s*(hours?|hrs?|h\b)',
      caseSensitive: false,
    ).firstMatch(s);
    if (hour != null) {
      final n = int.tryParse(hour.group(1) ?? '');
      if (n != null && n > 0) {
        return (n / 24).ceil().clamp(1, 3650).toInt();
      }
    }
    return null;
  }

  int? _convertDurationToDays(double amount, String unitRaw) {
    if (amount <= 0) return null;
    final u = unitRaw.trim().toLowerCase();
    if (u.isEmpty) return null;
    if (u == 'day' || u == 'days' || u == 'jour' || u == 'jours' || u == 'd') {
      return amount.round();
    }
    if (u == 'week' ||
        u == 'weeks' ||
        u == 'semaine' ||
        u == 'semaines' ||
        u == 'w') {
      return (amount * 7).round();
    }
    if (u == 'month' || u == 'months' || u == 'mois' || u == 'm') {
      return (amount * 30).round();
    }
    if (u == 'hour' || u == 'hours' || u == 'hr' || u == 'hrs' || u == 'h') {
      return (amount / 24).ceil().clamp(1, 3650).toInt();
    }
    return null;
  }

  int? _validityDaysFromStructured(dynamic value, {int depth = 0}) {
    if (depth > 5 || value == null) return null;

    if (value is Map) {
      final m = value.cast<dynamic, dynamic>();

      double? amountFromKeys(List<String> keys) {
        for (final k in keys) {
          final v = _planNum(m[k]);
          if (v != null && v > 0) return v;
        }
        return null;
      }

      String? unitFromKeys(List<String> keys) {
        for (final k in keys) {
          final t = _planText(m[k]);
          if (t != null && t.isNotEmpty) return t;
        }
        return null;
      }

      final durationValue = amountFromKeys(const [
        'validity',
        'validityDays',
        'validity_days',
        'duration',
        'durationDays',
        'duration_days',
        'expiry',
        'expiryDays',
        'expiration',
        'expirationDays',
        'validFor',
        'validForDays',
        'period',
      ]);
      final durationUnit = unitFromKeys(const [
        'validityUnit',
        'validity_unit',
        'durationUnit',
        'duration_unit',
        'periodUnit',
        'period_unit',
        'unit',
        'uom',
      ]);
      if (durationValue != null && durationUnit != null) {
        final converted = _convertDurationToDays(durationValue, durationUnit);
        if (converted != null && converted > 0) return converted;
      }
      if (durationValue != null && durationValue > 0) {
        return durationValue.round();
      }

      for (final v in m.values) {
        final nested = _validityDaysFromStructured(v, depth: depth + 1);
        if (nested != null && nested > 0) return nested;
      }
      return null;
    }

    if (value is Iterable) {
      for (final v in value) {
        final nested = _validityDaysFromStructured(v, depth: depth + 1);
        if (nested != null && nested > 0) return nested;
      }
      return null;
    }

    return null;
  }

  int? _validityDaysFromAny(List<dynamic> values) {
    for (final v in values) {
      final n = _planNum(v);
      if (n != null && n > 0) return n.round();
    }
    for (final v in values) {
      final structured = _validityDaysFromStructured(v);
      if (structured != null && structured > 0) return structured;
    }
    for (final v in values) {
      for (final t in _collectPlanTextValues(v)) {
        final d = _validityDaysFromText(t);
        if (d != null && d > 0) return d;
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _extractProviderPlanOptions(
    Map<String, dynamic> data,
  ) {
    final out = <Map<String, dynamic>>[];
    final allOps = (data['operatorPlans'] is List)
        ? (data['operatorPlans'] as List)
        : ((data['plans'] is List) ? (data['plans'] as List) : const []);

    for (final op in allOps) {
      if (op is! Map) continue;
      final opMap = op.cast<String, dynamic>();
      final opName =
          _planText(opMap['operatorName']) ?? _dataOperatorName ?? '—';
      final opHint = _planText(opMap['operatorHint']) ?? '';

      final providers = (opMap['providers'] is Map)
          ? (opMap['providers'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};

      for (final entry in providers.entries) {
        final providerKey = entry.key.toString().toLowerCase();
        final providerMap = (entry.value is Map)
            ? (entry.value as Map).cast<String, dynamic>()
            : const <String, dynamic>{};
        final providerPlans = (providerMap['plans'] is List)
            ? (providerMap['plans'] as List)
            : const [];

        for (final p in providerPlans) {
          if (p is! Map) continue;
          final plan = p.cast<String, dynamic>();
          final raw = (plan['raw'] is Map)
              ? (plan['raw'] as Map).cast<String, dynamic>()
              : const <String, dynamic>{};

          final description =
              _planText(plan['description']) ??
              _planText(raw['description']) ??
              _planText(raw['Description']);
          final planName =
              _planText(plan['planName']) ??
              _planText(plan['title']) ??
              _planText(plan['name']) ??
              _planText(raw['planName']) ??
              _planText(raw['title']) ??
              _planText(raw['name']) ??
              _planText(raw['Name']) ??
              _planText(raw['productName']) ??
              _planText(raw['ProductName']);
          final inferredDataMb = _dataMeasureMbFromAny([
            plan['dataMeasureMB'],
            plan['data_measure_mb'],
            raw['dataMeasureMB'],
            raw['data_measure_mb'],
            raw['DataMeasureMB'],
            raw['bundleSizeMb'],
            raw['BundleSizeMb'],
            raw['sizeMb'],
            raw['SizeMb'],
            plan['sizeLabel'],
            raw['sizeLabel'],
            raw['SizeLabel'],
            raw['bundleSize'],
            raw['BundleSize'],
            raw['allowance'],
            raw['Allowance'],
            raw['dataAmount'],
            raw['DataAmount'],
            raw['benefits'],
            raw['Benefits'],
            planName,
            description,
            plan,
            raw,
          ]);
          final explicitSizeLabel =
              _planText(plan['sizeLabel']) ??
              _planText(raw['sizeLabel']) ??
              _planText(raw['SizeLabel']) ??
              _planText(raw['bundleSize']) ??
              _planText(raw['BundleSize']);
          final sizeLabel =
              (explicitSizeLabel != null && explicitSizeLabel.isNotEmpty)
              ? explicitSizeLabel
              : ((inferredDataMb != null && inferredDataMb > 0)
                    ? _dataSizeLabelFromMb(inferredDataMb)
                    : null);
          final validityDays = _validityDaysFromAny([
            plan['validityDays'],
            plan['validity_days'],
            plan['validity'],
            plan['expiryDays'],
            plan['durationDays'],
            raw['validityDays'],
            raw['validity_days'],
            raw['validity'],
            raw['Validity'],
            raw['expiryDays'],
            raw['durationDays'],
            raw['expirationDays'],
            raw['expiration'],
            raw['validFor'],
            raw['validForDays'],
            raw['validityPeriod'],
            raw['ValidityPeriod'],
            raw['benefits'],
            raw['Benefits'],
            planName,
            description,
            plan,
            raw,
          ]);

          final amount = _planNum(
            plan['amountHTG'] ??
                plan['amount_htg'] ??
                plan['amount'] ??
                plan['localAmount'],
          );
          if (amount == null || amount <= 0) continue;

          out.add({
            'provider': _normalizeProviderKey(
              _planText(plan['provider']) ?? providerKey,
              fallback: (providerKey.isEmpty
                  ? 'auto'
                  : providerKey.toLowerCase()),
            ),
            'operatorName': _planText(plan['operatorName']) ?? opName,
            'operatorHint': _planText(plan['operatorHint']) ?? opHint,
            'amountHTG': amount,
            'amountUSD': _planNum(plan['amountUSD'] ?? plan['amount_usd']),
            'convertedUSD': _planNum(
              plan['convertedUSD'] ?? plan['converted_usd'],
            ),
            'fxRateHTGPerUSD': _planNum(
              plan['fxRateHTGPerUSD'] ?? plan['fx_rate_htg_per_usd'],
            ),
            'minUsdRequired': _planNum(
              plan['minUsdRequired'] ?? plan['min_usd_required'],
            ),
            'meetsMinUsd': plan['meetsMinUsd'] ?? plan['meets_min_usd'],
            'sizeLabel': sizeLabel,
            'dataMeasureMB': inferredDataMb,
            'validityDays': validityDays,
            'validityLabel': validityDays == null ? null : '$validityDays days',
            'description': description,
            'planName': planName,
            'priceAmount':
                _planNum(plan['priceAmount']) ??
                _planNum(plan['buyAmount']) ??
                _planNum(plan['providerPrice']) ??
                _planNum(raw['price']) ??
                _planNum(raw['Price']) ??
                _planNum(raw['retailPrice']) ??
                _planNum(raw['RetailPrice']) ??
                _planNum(raw['sendValue']) ??
                _planNum(raw['SendValue']),
            'priceCurrency':
                _planText(plan['priceCurrency']) ??
                _planText(plan['buyCurrency']) ??
                _planText(raw['priceCurrency']) ??
                _planText(raw['PriceCurrency']) ??
                _planText(raw['currency']) ??
                _planText(raw['Currency']) ??
                _planText(raw['sendCurrency']) ??
                _planText(raw['SendCurrencyIso']) ??
                _planText(raw['SendCurrency']),
            'priceIsEstimated':
                plan['priceIsEstimated'] ?? plan['price_is_estimated'],
            'source': _planText(plan['source']) ?? _planText(plan['rail']),
            'sku': _planText(plan['sku']),
          });
        }
      }
    }

    if (out.isEmpty && data['flatPlans'] is List) {
      for (final p in (data['flatPlans'] as List)) {
        if (p is! Map) continue;
        final plan = p.cast<String, dynamic>();

        final description = _planText(plan['description']);
        final planName =
            _planText(plan['planName']) ??
            _planText(plan['title']) ??
            _planText(plan['name']);
        final inferredDataMb = _dataMeasureMbFromAny([
          plan['dataMeasureMB'],
          plan['data_measure_mb'],
          plan['sizeLabel'],
          plan['bundleSize'],
          plan['allowance'],
          plan['dataAmount'],
          plan['benefits'],
          planName,
          description,
          plan,
        ]);
        final explicitSizeLabel = _planText(plan['sizeLabel']);
        final sizeLabel =
            (explicitSizeLabel != null && explicitSizeLabel.isNotEmpty)
            ? explicitSizeLabel
            : ((inferredDataMb != null && inferredDataMb > 0)
                  ? _dataSizeLabelFromMb(inferredDataMb)
                  : null);
        final validityDays = _validityDaysFromAny([
          plan['validityDays'],
          plan['validity_days'],
          plan['validity'],
          plan['expiryDays'],
          plan['durationDays'],
          plan['expirationDays'],
          plan['expiration'],
          plan['validFor'],
          plan['validForDays'],
          plan['validityPeriod'],
          plan['benefits'],
          planName,
          description,
          plan,
        ]);

        final amount = _planNum(
          plan['amountHTG'] ??
              plan['amount_htg'] ??
              plan['amount'] ??
              plan['localAmount'],
        );
        if (amount == null || amount <= 0) continue;
        out.add({
          'provider': _normalizeProviderKey(
            _planText(plan['provider']) ?? 'auto',
            fallback: 'auto',
          ),
          'operatorName':
              _planText(plan['operatorName']) ?? _dataOperatorName ?? '—',
          'operatorHint': _planText(plan['operatorHint']) ?? '',
          'amountHTG': amount,
          'amountUSD': _planNum(plan['amountUSD'] ?? plan['amount_usd']),
          'convertedUSD': _planNum(
            plan['convertedUSD'] ?? plan['converted_usd'],
          ),
          'fxRateHTGPerUSD': _planNum(
            plan['fxRateHTGPerUSD'] ?? plan['fx_rate_htg_per_usd'],
          ),
          'minUsdRequired': _planNum(
            plan['minUsdRequired'] ?? plan['min_usd_required'],
          ),
          'meetsMinUsd': plan['meetsMinUsd'] ?? plan['meets_min_usd'],
          'sizeLabel': sizeLabel,
          'dataMeasureMB': inferredDataMb,
          'validityDays': validityDays,
          'validityLabel': validityDays == null ? null : '$validityDays days',
          'description': description,
          'planName': planName,
          'priceAmount': _planNum(
            plan['priceAmount'] ?? plan['buyAmount'] ?? plan['providerPrice'],
          ),
          'priceCurrency': _planText(
            plan['priceCurrency'] ?? plan['buyCurrency'],
          ),
          'priceIsEstimated':
              plan['priceIsEstimated'] ?? plan['price_is_estimated'],
          'source': _planText(plan['source']) ?? _planText(plan['rail']),
          'sku': _planText(plan['sku']),
        });
      }
    }

    if (out.isEmpty) {
      for (final op in allOps) {
        if (op is! Map) continue;
        final m = op.cast<String, dynamic>();
        final candidates = [
          m['localPlans'],
          m['localSuggestedAmounts'],
          m['localFixedAmounts'],
        ];
        for (final c in candidates) {
          if (c is! List) continue;
          for (final v in c) {
            final n = _planNum(v);
            if (n == null || n <= 0) continue;
            out.add({
              'provider': 'auto',
              'operatorName':
                  _planText(m['operatorName']) ?? _dataOperatorName ?? '—',
              'operatorHint': _planText(m['operatorHint']) ?? '',
              'amountHTG': n,
              'amountUSD': null,
              'convertedUSD': null,
              'fxRateHTGPerUSD': null,
              'minUsdRequired': null,
              'meetsMinUsd': null,
              'sizeLabel': null,
              'dataMeasureMB': null,
              'validityDays': null,
              'validityLabel': null,
              'description': null,
              'planName': null,
              'priceAmount': null,
              'priceCurrency': null,
              'priceIsEstimated': null,
              'source': null,
              'sku': null,
            });
          }
        }
      }
    }

    out.sort((a, b) {
      final ap = (a['provider'] ?? '').toString();
      final bp = (b['provider'] ?? '').toString();
      if (ap != bp) return ap.compareTo(bp);
      final aa = (a['amountHTG'] as num?)?.toDouble() ?? 0;
      final bb = (b['amountHTG'] as num?)?.toDouble() ?? 0;
      return aa.compareTo(bb);
    });

    final uniq = <String, Map<String, dynamic>>{};
    for (final it in out) {
      final key =
          '${(it['provider'] ?? '').toString().toLowerCase()}|${((it['amountHTG'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}|${(it['sizeLabel'] ?? '').toString().toLowerCase()}|${(it['validityDays'] ?? '').toString().toLowerCase()}|${(it['sku'] ?? '').toString().toLowerCase()}|${(it['planName'] ?? '').toString().toLowerCase()}|${(it['description'] ?? '').toString().toLowerCase()}';
      uniq[key] = it;
    }

    return uniq.values.toList();
  }

  Map<String, Map<String, dynamic>> _extractProviderMeta(
    Map<String, dynamic> data,
    List<Map<String, dynamic>> options,
  ) {
    final meta = <String, Map<String, dynamic>>{
      'reloadly': {
        'provider': 'reloadly',
        'startAmountHTG': null,
        'startAmountUSD': null,
        'endpointSource': null,
        'endpointTotalPlans': 0,
        'totalPlans': 0,
      },
      'ding': {
        'provider': 'ding',
        'startAmountHTG': null,
        'startAmountUSD': null,
        'endpointSource': null,
        'endpointTotalPlans': 0,
        'totalPlans': 0,
      },
    };

    void mergeMinValue(Map<String, dynamic> target, String key, double? value) {
      if (value == null || value <= 0) return;
      final cur = _planNum(target[key]);
      if (cur == null || cur <= 0 || value < cur) {
        target[key] = value;
      }
    }

    final allOps = (data['operatorPlans'] is List)
        ? (data['operatorPlans'] as List)
        : ((data['plans'] is List) ? (data['plans'] as List) : const []);

    for (final op in allOps) {
      if (op is! Map) continue;
      final opMap = op.cast<String, dynamic>();
      final opMinHtg = _planNum(opMap['localMinAmount']);
      final providers = (opMap['providers'] is Map)
          ? (opMap['providers'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};

      for (final providerEntry in providers.entries) {
        final provider = _normalizeProviderKey(providerEntry.key, fallback: '');
        if (provider.isEmpty) continue;
        final bucket = meta[provider];
        if (bucket == null) continue;

        final pMap = (providerEntry.value is Map)
            ? (providerEntry.value as Map).cast<String, dynamic>()
            : const <String, dynamic>{};

        mergeMinValue(
          bucket,
          'startAmountHTG',
          _planNum(
            pMap['startAmountHTG'] ??
                pMap['start_amount_htg'] ??
                pMap['minAmountHTG'] ??
                pMap['min_amount_htg'] ??
                pMap['minAmount'] ??
                pMap['startAmount'] ??
                opMinHtg,
          ),
        );
        mergeMinValue(
          bucket,
          'startAmountUSD',
          _planNum(
            pMap['startAmountUSD'] ??
                pMap['start_amount_usd'] ??
                pMap['minUsd'] ??
                pMap['min_usd'] ??
                pMap['minUsdRequired'] ??
                pMap['min_usd_required'],
          ),
        );

        final source = _planText(pMap['source']);
        if ((bucket['endpointSource'] ?? '').toString().trim().isEmpty &&
            source != null &&
            source.isNotEmpty) {
          bucket['endpointSource'] = source;
        }

        final endpointTotal =
            _planNum(pMap['totalPlans'] ?? pMap['rawTotalPlans'])?.toInt() ?? 0;
        final currentEndpointTotal =
            _planNum(bucket['endpointTotalPlans'])?.toInt() ?? 0;
        if (endpointTotal > currentEndpointTotal) {
          bucket['endpointTotalPlans'] = endpointTotal;
        }
      }
    }

    for (final provider in ['reloadly', 'ding']) {
      final bucket = meta[provider]!;
      final providerPlans = options.where(
        (p) => _normalizeProviderKey(p['provider'], fallback: '') == provider,
      );
      final list = providerPlans.toList();
      bucket['totalPlans'] = list.length;
      if (list.isEmpty) continue;

      double? minHtg;
      double? minUsd;
      for (final plan in list) {
        final htg = _planNum(plan['amountHTG']);
        if (htg != null && htg > 0 && (minHtg == null || htg < minHtg)) {
          minHtg = htg;
        }
        final usd = _planUsdValue(plan);
        if (usd != null && usd > 0 && (minUsd == null || usd < minUsd)) {
          minUsd = usd;
        }
      }
      mergeMinValue(bucket, 'startAmountHTG', minHtg);
      mergeMinValue(bucket, 'startAmountUSD', minUsd);
    }

    return meta;
  }

  Future<void> _loadDataPlans({
    String? msisdn,
    int? operatorId,
    String? provider,
    bool silentError = true,
  }) async {
    if (mounted) {
      setState(() {
        _loadingDataPlans = true;
        if (!silentError) _dataPlansError = null;
      });
    }

    try {
      final q = <String, String>{};
      final m = (msisdn ?? '').trim();
      if (m.isNotEmpty) q['msisdn'] = m;
      if (operatorId != null && operatorId > 0) {
        q['operatorId'] = '$operatorId';
      }
      final providerKey = _normalizeProviderKey(
        provider ?? _dataProviderFilter,
      );
      if (providerKey == 'reloadly' || providerKey == 'ding') {
        q['provider'] = providerKey;
      }

      const endpoints = <String>[
        '/api/data/plans/ht',
        '/api/reseller/data/plans/ht',
        '/api/data/plans',
        '/api/reseller/data/plans',
        '/api/plans/ht',
        '/api/reseller/plans/ht',
      ];

      Map<String, dynamic>? data;
      String? lastErr;
      bool timeoutHit = false;
      for (final ep in endpoints) {
        final uri = Uri.parse(
          '$apiBase$ep',
        ).replace(queryParameters: q.isEmpty ? null : q);
        try {
          final resp = await http.get(uri).timeout(const Duration(seconds: 20));
          final decoded = await _readJson(resp);
          if (resp.statusCode == 200 && decoded['ok'] == true) {
            data = decoded;
            break;
          }
          lastErr =
              (decoded['error'] ??
                      decoded['message'] ??
                      'HTTP ${resp.statusCode} sur $ep')
                  .toString();
        } on TimeoutException {
          timeoutHit = true;
          lastErr = 'Timeout sur $ep';
        } catch (e) {
          lastErr = 'Erreur réseau sur $ep';
          if (e.toString().trim().isNotEmpty) {
            lastErr = '$lastErr: ${e.toString().trim()}';
          }
        }
      }

      if (data == null) {
        if (!silentError && mounted) {
          setState(() {
            _dataPlansError = timeoutHit
                ? 'Timeout chargement plans Data (API: $apiBase).'
                : 'Erreur chargement plans Data (API: $apiBase). ${lastErr ?? ''}'
                      .trim();
            _dataPlans = [];
            _dataPlanOptions = [];
            _dataProviderMeta = {};
          });
        }
        return;
      }

      final options = _extractProviderPlanOptions(data);
      final providerMeta = _extractProviderMeta(data, options);
      final amounts =
          options
              .map((e) => (e['amountHTG'] as num?)?.toDouble())
              .whereType<double>()
              .toSet()
              .toList()
            ..sort((a, b) => a.compareTo(b));

      if (!mounted) return;
      setState(() {
        _dataPlanOptions = options;
        _dataProviderMeta = providerMeta;
        _dataPlans = amounts;
        _dataPlansError = null;

        final selected = _normalizeProviderKey(
          _dataSelectedProvider,
          fallback: '',
        );
        if (selected.isNotEmpty &&
            !options.any(
              (o) => (o['provider'] ?? '').toString().toLowerCase() == selected,
            )) {
          _dataSelectedProvider = null;
          _dataSelectedSizeLabel = null;
        }

        final activeFilter = _normalizeProviderKey(_dataProviderFilter);
        if (activeFilter != 'all' &&
            !options.any(
              (o) =>
                  _normalizeProviderKey(o['provider'], fallback: '') ==
                  activeFilter,
            )) {
          _dataSelectedProvider = null;
          _dataSelectedSizeLabel = null;
        }
      });
    } catch (e) {
      if (!silentError && mounted) {
        setState(() {
          _dataPlansError =
              'Erreur réseau chargement plans Data (API: $apiBase). ${e.toString()}'
                  .trim();
          _dataPlans = [];
          _dataPlanOptions = [];
          _dataProviderMeta = {};
        });
      }
    } finally {
      if (mounted) setState(() => _loadingDataPlans = false);
    }
  }

  Future<void> _submitTopup() async {
    if (_sendingTopup || _paymentFlowBusy) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    if (!_topupFormKey.currentState!.validate()) return;

    final msisdn = _fullMsisdn();
    final amountText = _amountController.text.trim().replaceAll(',', '.');
    final amount = double.tryParse(amountText);

    if (amount == null || amount <= 0) {
      setState(() => _topupError = 'Montant HTG invalide.');
      await FeedbackFX.fail();
      return;
    }

    if (_operatorId == null) {
      await _detectNetwork();
      if (_operatorId == null) return;
    }

    if (_minAmount != null && amount < _minAmount!) {
      setState(
        () => _topupError =
            'Montant minimum pour $_operatorName est ${_minAmount!.toStringAsFixed(0)} HTG.',
      );
      await FeedbackFX.fail();
      return;
    }

    _PosSalePaymentMethod? paymentMethod;
    setState(() {
      _paymentFlowBusy = true;
      _topupError = null;
      _topupOk = null;
    });
    try {
      paymentMethod = await _pickSalePaymentMethod(
        saleLabel: 'Topup',
        amountHtg: amount,
        includeExternalWallets: true,
      );
      if (paymentMethod == null) {
        setState(() => _topupError = 'Paiement annulé.');
        return;
      }

      final paymentApproved = paymentMethod == _PosSalePaymentMethod.cash
          ? await _runTimedSalePaymentStep(
              title: 'Paiement cash',
              progressLabel: 'Collectez le cash du client...',
              doneLabel: 'Cash reçu. Finaliser la recharge ?',
              doneIcon: Icons.payments_rounded,
            )
          : paymentMethod == _PosSalePaymentMethod.moncash
          ? await _recordExternalPaymentForSale(
              saleLabel: 'Topup',
              amountHtg: amount,
              customerPhone: msisdn,
              method: paymentMethod,
            )
          : paymentMethod == _PosSalePaymentMethod.natcash
          ? await _recordExternalPaymentForSale(
              saleLabel: 'Topup',
              amountHtg: amount,
              customerPhone: msisdn,
              method: paymentMethod,
            )
          : await _runStripeCheckoutPaymentForSale(
              saleLabel: 'Topup',
              amountHtg: amount,
              msisdn: msisdn,
            );
      if (!paymentApproved) {
        setState(() => _topupError = 'Paiement non confirmé.');
        await FeedbackFX.fail();
        return;
      }
    } finally {
      if (mounted) setState(() => _paymentFlowBusy = false);
    }

    final selectedPaymentMethod = paymentMethod;

    setState(() {
      _sendingTopup = true;
      _topupError = null;
      _topupOk = null;
    });

    try {
      final uri = Uri.parse('$apiBase/api/topup/ht');
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'phone': msisdn,
              'amountHTG': amount,
              'operatorId': _operatorId,
              'note': 'POS Flutter – ${widget.agentName}',
              'agentName': widget.agentName,
              'resellerId': widget.resellerId,
              'paymentMethod': _salePaymentValue(selectedPaymentMethod),
            }),
          )
          .timeout(const Duration(seconds: 25));

      final data = await _readJson(resp);

      if (resp.statusCode != 200 || data['ok'] != true) {
        setState(() {
          _topupError =
              data['error'] ??
              'Erreur de recharge: aucune voie (Ding / Reloadly) n’a pu traiter la transaction.';
        });
        await FeedbackFX.fail();
        return;
      }

      final opName = (data['operatorName'] ?? _operatorName ?? '—').toString();
      final sentAmount = amount;
      final receivedAmount = _extractReceivedAmount(data, sentAmount);
      final createdAt = DateTime.now().toIso8601String();

      setState(() {
        _topupOk =
            '✅ Recharge envoyée à ${data['msisdn']} ($opName) • ${receivedAmount.toStringAsFixed(0)} HTG • ${_salePaymentLabel(selectedPaymentMethod)}';

        _lastReceipt = {
          'agentName': widget.agentName,
          'msisdn': (data['msisdn'] ?? msisdn).toString().replaceAll('+', ''),
          'operatorName': opName,
          'amountHTG': sentAmount.toStringAsFixed(0),
          'clientAmountHTG': receivedAmount.toStringAsFixed(0),
          'paymentLabel': _salePaymentLabel(selectedPaymentMethod),
          'createdAt': _fmtDate(createdAt),
        };

        _amountController.clear();
        _phone8Controller.clear();
        _operatorName = null;
        _operatorId = null;
        _minAmount = null;
      });

      final localTopupTx = _buildLocalTopupHistoryTx(
        msisdn: (data['msisdn'] ?? msisdn).toString(),
        operatorName: opName,
        amountHTG: sentAmount,
        netHTG: receivedAmount,
        productType: 'airtime',
        status: (data['status'] ?? 'SUCCESS').toString().toUpperCase(),
        provider: (data['provider'] ?? data['source']).toString(),
        paymentLabel: _salePaymentLabel(selectedPaymentMethod),
      );
      _upsertRecentHistoryTx(localTopupTx);

      try {
        await _printReceipt();
      } catch (_) {
        _toast('Recharge réussie, mais impression échouée.');
      }
      await FeedbackFX.success();
      await _loadDashboard();
      _upsertRecentHistoryTx(localTopupTx);
    } on TimeoutException {
      setState(() => _topupError = 'Timeout recharge. Réessayez.');
      await FeedbackFX.fail();
    } catch (_) {
      setState(() => _topupError = 'Erreur réseau lors de l’envoi.');
      await FeedbackFX.fail();
    } finally {
      if (mounted) setState(() => _sendingTopup = false);
    }
  }

  Future<void> _submitDataTopup() async {
    if (_sendingData || _paymentFlowBusy) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    if (!_dataFormKey.currentState!.validate()) return;

    final msisdn = _dataFullMsisdn();
    final amountRaw = _dataAmountController.text.trim();
    if (amountRaw.isEmpty) {
      setState(() => _dataError = 'Choisissez un plan internet/data.');
      await FeedbackFX.fail();
      return;
    }
    final amountText = amountRaw.replaceAll(',', '.');
    final amount = double.tryParse(amountText);

    if (amount == null || amount <= 0) {
      setState(() => _dataError = 'Plan data invalide. Choisissez un plan.');
      await FeedbackFX.fail();
      return;
    }

    if (_dataOperatorId == null) {
      await _detectDataNetwork();
      if (_dataOperatorId == null) return;
    }

    if (_dataMinAmount != null && amount < _dataMinAmount!) {
      setState(
        () => _dataError =
            'Montant minimum pour $_dataOperatorName est ${_dataMinAmount!.toStringAsFixed(0)} HTG.',
      );
      await FeedbackFX.fail();
      return;
    }

    _PosSalePaymentMethod? paymentMethod;
    setState(() {
      _paymentFlowBusy = true;
      _dataError = null;
      _dataOk = null;
    });
    try {
      paymentMethod = await _pickSalePaymentMethod(
        saleLabel: 'Data',
        amountHtg: amount,
        includeExternalWallets: true,
      );
      if (paymentMethod == null) {
        setState(() => _dataError = 'Paiement annulé.');
        return;
      }

      final paymentApproved = paymentMethod == _PosSalePaymentMethod.cash
          ? await _runTimedSalePaymentStep(
              title: 'Paiement cash',
              progressLabel: 'Collectez le cash du client...',
              doneLabel: 'Cash reçu. Finaliser la data ?',
              doneIcon: Icons.payments_rounded,
            )
          : paymentMethod == _PosSalePaymentMethod.moncash ||
                paymentMethod == _PosSalePaymentMethod.natcash
          ? await _recordExternalPaymentForSale(
              saleLabel: 'Data',
              amountHtg: amount,
              customerPhone: msisdn,
              method: paymentMethod,
            )
          : await _runStripeCheckoutPaymentForSale(
              saleLabel: 'Data',
              amountHtg: amount,
              msisdn: msisdn,
            );
      if (!paymentApproved) {
        setState(() => _dataError = 'Paiement non confirmé.');
        await FeedbackFX.fail();
        return;
      }
    } finally {
      if (mounted) setState(() => _paymentFlowBusy = false);
    }

    final selectedPaymentMethod = paymentMethod;

    setState(() {
      _sendingData = true;
      _dataError = null;
      _dataOk = null;
      _showDataSendOverlay = true;
      _dataSendOverlayProcessing = true;
      _dataSendOverlaySuccess = false;
      _dataSendOverlayTitle = 'Traitement en cours';
      _dataSendOverlayMessage = 'Envoi du plan data...';
    });

    try {
      String selectedProvider = _normalizeProviderKey(
        _dataSelectedProvider,
        fallback: _dataProviderFilter,
      );
      final payloadMap = <String, dynamic>{
        'phone': msisdn,
        'amountHTG': amount,
        'operatorId': _dataOperatorId,
        'productType': 'data',
        'serviceType': 'data',
        'note': 'POS Flutter Data – ${widget.agentName}',
        'agentName': widget.agentName,
        'resellerId': widget.resellerId,
        'paymentMethod': _salePaymentValue(selectedPaymentMethod),
      };
      if (selectedProvider == 'reloadly' || selectedProvider == 'ding') {
        payloadMap['forceProvider'] = selectedProvider;
      }
      final payload = jsonEncode(payloadMap);

      const endpoints = <String>[
        '/api/data/ht',
        '/api/reseller/data/ht',
        '/api/reseller/data-topup',
      ];

      Map<String, dynamic>? data;
      String? lastErr;
      for (final ep in endpoints) {
        final uri = Uri.parse('$apiBase$ep');
        final resp = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(const Duration(seconds: 25));

        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded['ok'] == true) {
          data = decoded;
          break;
        }
        lastErr = (decoded['error'] ?? 'HTTP ${resp.statusCode} sur $ep')
            .toString();
      }

      final responseData = data;
      if (responseData == null) {
        final failure =
            lastErr ??
            'Erreur Data: aucune voie (Ding / Reloadly) n’a pu traiter la transaction.';
        setState(() {
          _dataError = failure;
        });
        await _showDataSendResultOverlay(success: false, message: failure);
        await FeedbackFX.fail();
        return;
      }

      final opName = (responseData['operatorName'] ?? _dataOperatorName ?? '—')
          .toString();
      final sentAmount = amount;
      final receivedAmount = _extractReceivedAmount(responseData, sentAmount);
      final createdAt = DateTime.now().toIso8601String();

      setState(() {
        _dataOk =
            '✅ Data envoyée à ${responseData['msisdn']} ($opName) • ${receivedAmount.toStringAsFixed(0)} HTG • ${_salePaymentLabel(selectedPaymentMethod)}';

        _lastReceipt = {
          'agentName': widget.agentName,
          'msisdn': (responseData['msisdn'] ?? msisdn).toString().replaceAll(
            '+',
            '',
          ),
          'operatorName': '$opName (Data)',
          'amountHTG': sentAmount.toStringAsFixed(0),
          'clientAmountHTG': receivedAmount.toStringAsFixed(0),
          'paymentLabel': _salePaymentLabel(selectedPaymentMethod),
          'createdAt': _fmtDate(createdAt),
        };

        _dataAmountController.clear();
        _dataPhone8Controller.clear();
        _dataOperatorName = null;
        _dataOperatorId = null;
        _dataMinAmount = null;
        _dataSelectedProvider = null;
        _dataSelectedSizeLabel = null;
      });
      await _showDataSendResultOverlay(success: true, message: _dataOk!);

      final localDataTx = _buildLocalTopupHistoryTx(
        msisdn: (responseData['msisdn'] ?? msisdn).toString(),
        operatorName: opName,
        amountHTG: sentAmount,
        netHTG: receivedAmount,
        productType: 'data',
        status: (responseData['status'] ?? 'SUCCESS').toString().toUpperCase(),
        provider: (responseData['provider'] ?? responseData['source'])
            .toString(),
        paymentLabel: _salePaymentLabel(selectedPaymentMethod),
      );
      _upsertRecentHistoryTx(localDataTx);

      try {
        await _printReceipt();
      } catch (_) {
        _toast('Data réussie, mais impression échouée.');
      }
      await FeedbackFX.success();
      await _loadDashboard();
      _upsertRecentHistoryTx(localDataTx);
    } on TimeoutException {
      setState(() => _dataError = 'Timeout Data. Réessayez.');
      await _showDataSendResultOverlay(success: false, message: _dataError!);
      await FeedbackFX.fail();
    } catch (_) {
      setState(() => _dataError = 'Erreur réseau lors de l’envoi.');
      await _showDataSendResultOverlay(success: false, message: _dataError!);
      await FeedbackFX.fail();
    } finally {
      if (mounted) setState(() => _sendingData = false);
    }
  }

  Future<void> _showDataSendResultOverlay({
    required bool success,
    required String message,
  }) async {
    if (!mounted) return;
    setState(() {
      _showDataSendOverlay = true;
      _dataSendOverlayProcessing = false;
      _dataSendOverlaySuccess = success;
      _dataSendOverlayTitle = success
          ? 'Transaction réussie'
          : 'Transaction échouée';
      _dataSendOverlayMessage = message.trim().isEmpty
          ? (success ? 'Plan data envoyé.' : 'Échec envoi plan data.')
          : message;
    });

    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    setState(() => _showDataSendOverlay = false);
    if (_tabs.index != 1) _tabs.animateTo(1);
  }

  void _pickAmount(int v) {
    setState(() {
      _amountController.text = v.toString();
      _topupError = null;
      _topupOk = null;
    });
  }

  void _pickDataAmount(num v) {
    final n = v.toDouble();
    setState(() {
      _dataAmountController.text = n % 1 == 0
          ? n.toStringAsFixed(0)
          : n.toStringAsFixed(2);
      _dataError = null;
      _dataOk = null;
      _dataSelectedProvider = null;
      _dataSelectedSizeLabel = null;
    });
  }

  String _providerLabel(String providerRaw) {
    final p = providerRaw.trim().toLowerCase();
    if (p == 'reloadly') return 'Reloadly';
    if (p == 'ding') return 'Ding';
    return p.isEmpty ? 'Auto' : p.toUpperCase();
  }

  bool _asBool(dynamic v) {
    if (v is bool) return v;
    final s = (v ?? '').toString().trim().toLowerCase();
    return s == '1' || s == 'true' || s == 'yes' || s == 'on';
  }

  double _planRequiredMinUsd(Map<String, dynamic> _) {
    return 0;
  }

  double _planFxRate(Map<String, dynamic> plan) {
    final fx = _planNum(plan['fxRateHTGPerUSD'] ?? plan['fx_rate_htg_per_usd']);
    if (fx != null && fx > 0) return fx;
    return 130;
  }

  double? _planUsdValue(Map<String, dynamic> plan) {
    final amountUsd = _planNum(plan['amountUSD'] ?? plan['amount_usd']);
    if (amountUsd != null && amountUsd > 0) return amountUsd;

    final priceAmount = _planNum(plan['priceAmount'] ?? plan['price_amount']);
    final currency = (plan['priceCurrency'] ?? plan['price_currency'])
        .toString()
        .trim()
        .toUpperCase();
    if (priceAmount != null && priceAmount > 0) {
      if (currency == 'USD') return priceAmount;
      if (currency == 'HTG') return priceAmount / _planFxRate(plan);
    }

    final converted = _planNum(plan['convertedUSD'] ?? plan['converted_usd']);
    if (converted != null && converted > 0) return converted;

    final htg = _planNum(plan['amountHTG'] ?? plan['amount_htg']);
    if (htg != null && htg > 0) return htg / _planFxRate(plan);
    return null;
  }

  bool _planMeetsMinUsdClient(Map<String, dynamic> plan) {
    return true;
  }

  String _fmtUsdShort(double v) {
    return v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  }

  String _planSizeLabel(Map<String, dynamic> plan) {
    final sizeLabel = (plan['sizeLabel'] ?? '').toString().trim();
    if (sizeLabel.isNotEmpty) return sizeLabel;

    final dataMb = (plan['dataMeasureMB'] as num?)?.toDouble();
    if (dataMb == null || dataMb <= 0) return '';
    return dataMb >= 1024
        ? '${(dataMb / 1024).toStringAsFixed(((dataMb / 1024) % 1 == 0) ? 0 : 2)} GB'
        : '${dataMb.toStringAsFixed(dataMb % 1 == 0 ? 0 : 2)} MB';
  }

  String _planTitleLabel(Map<String, dynamic> plan) {
    final name = (plan['planName'] ?? '').toString().trim();
    if (name.isNotEmpty) return name.toUpperCase();

    final desc = (plan['description'] ?? '').toString().trim();
    if (desc.isNotEmpty) {
      final head = desc.split(RegExp(r'[\n•.]')).first.trim();
      if (head.isNotEmpty) {
        return head.length > 34
            ? '${head.substring(0, 34).toUpperCase()}...'
            : head.toUpperCase();
      }
    }

    final size = _planSizeLabel(plan);
    if (size.isNotEmpty) return 'PLAN $size';

    final amount = (plan['amountHTG'] as num?)?.toDouble() ?? 0;
    return 'PLAN ${_fmtHtgChip(amount)}';
  }

  String _planDescriptionLabel(Map<String, dynamic> plan) {
    final desc = (plan['description'] ?? '').toString().trim();
    if (desc.isNotEmpty) {
      return desc
          .replaceAll(RegExp(r'^[•\-\s]+'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    final size = _planSizeLabel(plan);
    if (size.isNotEmpty) return '$size de data.';

    return 'Forfait data disponible pour ce numéro.';
  }

  String _planPriceLabel(Map<String, dynamic> plan) {
    final htg = _planNum(plan['amountHTG'] ?? plan['amount_htg']);
    if (htg != null && htg > 0) return _fmtHtgChip(htg);

    final usd = _planUsdValue(plan);
    if (usd != null && usd > 0) {
      final fx = _planFxRate(plan);
      return _fmtHtgChip(usd * fx);
    }

    final amount = _planNum(plan['priceAmount'] ?? plan['price_amount']);
    final currency = (plan['priceCurrency'] ?? plan['price_currency'])
        .toString()
        .trim()
        .toUpperCase();
    if (amount != null && amount > 0 && currency.isNotEmpty) {
      if (currency == 'HTG') return _fmtHtgChip(amount);
      if (currency == 'USD') return _fmtHtgChip(amount * _planFxRate(plan));
    }
    return 'N/A';
  }

  String _planValidityLabel(Map<String, dynamic> plan) {
    final explicit = _planText(plan['validityLabel'] ?? plan['validity_label']);
    if (explicit != null && explicit.isNotEmpty) return explicit;

    final directDays = _validityDaysFromAny([
      plan['validityDays'],
      plan['validity_days'],
      plan['validity'],
      plan['expiryDays'],
      plan['durationDays'],
    ]);
    if (directDays != null && directDays > 0) {
      return '$directDays days';
    }

    final text = [
      (plan['planName'] ?? '').toString(),
      (plan['description'] ?? '').toString(),
      (plan['sizeLabel'] ?? '').toString(),
      _planDescriptionLabel(plan),
    ].join(' ').replaceAll('\n', ' ').trim();
    final parsed = _validityDaysFromText(text);
    if (parsed != null && parsed > 0) return '$parsed days';
    return '';
  }

  bool _isPlanMarkedPopular(Map<String, dynamic> plan) {
    final joined =
        '${(plan['planName'] ?? '').toString()} ${(plan['description'] ?? '').toString()}'
            .toLowerCase();
    return joined.contains('most popular') ||
        joined.contains('popular') ||
        joined.contains('premium');
  }

  bool _isDataPlanSelected(Map<String, dynamic> plan) {
    if (!_planMeetsMinUsdClient(plan)) return false;
    final selectedProvider = _normalizeProviderKey(
      _dataSelectedProvider,
      fallback: '',
    );
    final provider = _normalizeProviderKey(plan['provider'], fallback: '');
    if (selectedProvider.isNotEmpty && provider != selectedProvider) {
      return false;
    }

    final selectedSize = (_dataSelectedSizeLabel ?? '').trim().toLowerCase();
    final size = _planSizeLabel(plan).trim().toLowerCase();
    final amount = (plan['amountHTG'] as num?)?.toDouble() ?? -1;
    final typedAmount =
        double.tryParse(
          _dataAmountController.text.trim().replaceAll(',', '.'),
        ) ??
        -2;
    if (selectedSize.isNotEmpty) return selectedSize == size;
    return (typedAmount - amount).abs() < 0.001;
  }

  Widget _dataPlanOfferCard(
    Map<String, dynamic> plan, {
    required bool isMostPopular,
  }) {
    if (!_planMeetsMinUsdClient(plan)) {
      return const SizedBox.shrink();
    }
    final title = _planTitleLabel(plan);
    final desc = _planDescriptionLabel(plan);
    final price = _planPriceLabel(plan);
    final provider = _providerLabel((plan['provider'] ?? '').toString());
    final operatorName = (plan['operatorName'] ?? _dataOperatorName ?? '')
        .toString()
        .trim();
    final sizeLabel = _planSizeLabel(plan);
    final amountHtg = _planNum(plan['amountHTG']) ?? 0;
    final usd = _planUsdValue(plan);
    final minUsd = _planRequiredMinUsd(plan);
    final fx = _planFxRate(plan);
    final estimated = _asBool(
      plan['priceIsEstimated'] ?? plan['price_is_estimated'],
    );
    final validity = _planValidityLabel(plan);
    final validityLabel = validity.isEmpty ? 'N/A' : validity;
    final dataLabel = sizeLabel.isEmpty ? 'N/A' : sizeLabel;
    final selected = _isDataPlanSelected(plan);

    final cardBorder = selected
        ? const Color(0xFF0284C7)
        : (isMostPopular ? const Color(0xFFF97316) : const Color(0xFFB9CAD7));
    final cardBg = selected ? const Color(0xFFF0F9FF) : const Color(0xFFFFFFFF);
    final metaParts = <String>[
      if (estimated) 'Prix estimé',
      if (amountHtg <= 0 && usd != null && usd > 0)
        'Eq. ${_fmtHtgChip(usd * fx)}',
    ];
    final networkLabel = operatorName.isEmpty ? provider : operatorName;

    return InkWell(
      onTap: () => _previewDataPlanBeforeSend(plan),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: cardBorder,
            width: isMostPopular ? 1.9 : 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMostPopular) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF97316),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Most Popular',
                  style: posTiny.copyWith(color: const Color(0xFF0B5563)),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: posTitle.copyWith(color: const Color(0xFF0B5563)),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  constraints: const BoxConstraints(minWidth: 110),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9F99D),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    price,
                    textAlign: TextAlign.center,
                    style: posText.copyWith(
                      color: const Color(0xFF0B5563),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Réseau: $networkLabel • ${provider.toUpperCase()}',
              style: posTiny.copyWith(color: const Color(0xFF0B5563)),
            ),
            const SizedBox(height: 6),
            Text(
              'Data: $dataLabel',
              style: posSmall.copyWith(
                color: const Color(0xFF0F766E),
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Validity: $validityLabel',
              style: posSmall.copyWith(
                color: const Color(0xFF92400E),
                fontWeight: FontWeight.w900,
              ),
            ),
            if (metaParts.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                metaParts.join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: posTiny.copyWith(color: const Color(0xFF647B84)),
              ),
            ],
            const SizedBox(height: 6),
            if (minUsd > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Min ${_fmtUsdShort(minUsd)} USD • FX ${fx.toStringAsFixed(2)}',
                  style: posTiny.copyWith(color: const Color(0xFF075985)),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              desc,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: posSmall.copyWith(
                color: const Color(0xFF647B84),
                height: 1.3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _previewDataPlanBeforeSend(Map<String, dynamic> plan) async {
    final amount = (plan['amountHTG'] as num?)?.toDouble();
    if (amount == null || amount <= 0 || !mounted) return;

    final title = _planTitleLabel(plan);
    final provider = _providerLabel((plan['provider'] ?? '').toString());
    final operatorName = (plan['operatorName'] ?? _dataOperatorName ?? '')
        .toString()
        .trim();
    final networkLabel = operatorName.isEmpty ? provider : operatorName;
    final dataLabel = _planSizeLabel(plan).trim().isEmpty
        ? 'N/A'
        : _planSizeLabel(plan).trim();
    final validity = _planValidityLabel(plan);
    final validityLabel = validity.isEmpty ? 'N/A' : validity;
    final amountLabel = _fmtHtgChip(amount);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Détails du plan',
                  style: posTitle.copyWith(color: moncashOrange),
                ),
                const SizedBox(height: 10),
                Text(title, style: posText.copyWith(color: ink)),
                const SizedBox(height: 8),
                Text(
                  'Réseau: $networkLabel • ${provider.toUpperCase()}',
                  style: posSmall.copyWith(color: muted),
                ),
                const SizedBox(height: 4),
                Text(
                  'Data: $dataLabel',
                  style: posSmall.copyWith(color: const Color(0xFF86EFAC)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Validity: $validityLabel',
                  style: posSmall.copyWith(color: const Color(0xFFFDE68A)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Montant à débiter: $amountLabel',
                  style: posSmall.copyWith(color: moncashOrange),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: stroke),
                          foregroundColor: ink,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text('Fermer', style: posSmall),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _orangeButton(
                        onTap: () {
                          Navigator.pop(ctx);
                          _pickDataPlan(plan);
                        },
                        child: Text(
                          'Choisir',
                          style: posSmall.copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _orangeButton(
                  onTap: _sendingData || _paymentFlowBusy
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          _pickDataPlan(plan);
                          await Future<void>.delayed(
                            const Duration(milliseconds: 80),
                          );
                          if (!mounted) return;
                          await _submitDataTopup();
                        },
                  child: Text(
                    'Choisir et envoyer',
                    style: posSmall.copyWith(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _pickDataPlan(Map<String, dynamic> plan) {
    final amount = (plan['amountHTG'] as num?)?.toDouble();
    if (amount == null || amount <= 0) return;
    final provider = _normalizeProviderKey(plan['provider'], fallback: '');
    final sizeLabel = _planSizeLabel(plan);

    _pickDataAmount(amount);
    setState(() {
      _dataSelectedProvider = (provider == 'reloadly' || provider == 'ding')
          ? provider
          : null;
      _dataSelectedSizeLabel = sizeLabel.isEmpty ? null : sizeLabel;
    });
  }

  Future<void> _moncashRequest() async {
    await _launchExternalWalletApp(ExternalWalletApp.moncash);
  }

  Future<void> _fundWithNatcash() async {
    await _launchExternalWalletApp(ExternalWalletApp.natcash);
  }

  Future<void> _launchExternalWalletApp(ExternalWalletApp wallet) async {
    final label = ExternalWalletAppLauncher.walletLabel(wallet);
    if (defaultTargetPlatform != TargetPlatform.android) {
      _toast('$label payments are available on Android POS.');
      await FeedbackFX.fail();
      return;
    }
    if (wallet == ExternalWalletApp.moncash) {
      setState(() => _moncashLoading = true);
    }
    try {
      final installed = await ExternalWalletAppLauncher.isInstalled(wallet);
      if (!installed) {
        _toast('Set up $label payments on this device first.');
        await FeedbackFX.fail();
        return;
      }
      final opened = await ExternalWalletAppLauncher.launch(wallet);
      if (!opened) {
        _toast('$label payments are not ready on this device.');
        await FeedbackFX.fail();
        return;
      }
      _toast(
        'Complete the $label payment, then return to Seza and tap Record $label Payment.',
      );
      await FeedbackFX.success();
    } on PlatformException catch (_) {
      _toast('$label payments are not ready on this device.');
      await FeedbackFX.fail();
    } finally {
      if (wallet == ExternalWalletApp.moncash && mounted) {
        setState(() => _moncashLoading = false);
      }
    }
  }

  _PosSalePaymentMethod _externalMethodFromText(String raw) {
    return raw.toLowerCase().contains('nat')
        ? _PosSalePaymentMethod.natcash
        : _PosSalePaymentMethod.moncash;
  }

  Future<void> _toggleOverlayReceiptBubble() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      _toast('Overlay receipt is Android only.');
      return;
    }
    try {
      final hasPermission =
          await SezaOverlayReceiptService.hasOverlayPermission();
      if (!hasPermission) {
        await SezaOverlayReceiptService.requestOverlayPermission();
        _toast(
          'Approve "Display over other apps", then tap this button again.',
        );
        return;
      }
      if (_overlayBubbleRunning) {
        await SezaOverlayReceiptService.stopOverlay();
        if (mounted) setState(() => _overlayBubbleRunning = false);
        _toast('Seza floating receipt bubble stopped.');
        return;
      }
      await SezaOverlayReceiptService.startOverlay();
      if (mounted) setState(() => _overlayBubbleRunning = true);
      _toast('Seza floating receipt bubble is active.');
    } catch (e) {
      _toast(
        'Overlay unavailable: ${e.toString().replaceFirst("Exception: ", "")}',
      );
    }
  }

  Future<void> _handleOverlayReceiptEvent(SezaOverlayReceiptEvent event) async {
    final amount = double.tryParse(event.amountHTG.replaceAll(',', '.'));
    final reference = event.referenceId.trim();
    if (amount == null || amount <= 0 || reference.isEmpty) {
      _toast('Overlay receipt ignored: amount or reference missing.');
      await FeedbackFX.fail();
      return;
    }
    await _recordExternalPaymentConfirmed(
      method: _externalMethodFromText(event.paymentMethod),
      amount: amount,
      customer: event.phone,
      reference: reference,
      feeOverride: double.tryParse(event.feeHTG.replaceAll(',', '.')),
      totalOverride: double.tryParse(event.totalHTG.replaceAll(',', '.')),
      action: event.action.isEmpty ? 'print' : event.action,
    );
  }

  Future<void> _recordExternalPaymentConfirmed({
    required _PosSalePaymentMethod method,
    required double amount,
    required String customer,
    required String reference,
    double? feeOverride,
    double? totalOverride,
    String saleType = 'external_payment',
    String notes = '',
    String action = 'print',
  }) async {
    if (_recordingExternalPayment) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    final rail = _salePaymentValue(method);
    final label = _salePaymentLabel(method);
    if (amount <= 0 || reference.trim().isEmpty) {
      _toast('Montant ou reference invalide.');
      await FeedbackFX.fail();
      return;
    }

    setState(() => _recordingExternalPayment = true);
    try {
      final idempotencyKey = SezaApiClient.newIdempotencyKey();
      final payload = <String, dynamic>{
        'resellerId': widget.resellerId,
        'agentName': widget.agentName,
        'paymentMethod': rail,
        'amountHTG': amount,
        'customerPhone': customer,
        'referenceId': reference,
        'transactionType': saleType,
        'saleType': saleType,
        'notes': notes,
        'feeRate': _externalWalletPlatformFeeRate,
        'source': 'android_overlay_receipt',
        'idempotencyKey': idempotencyKey,
      };
      if (totalOverride != null && totalOverride > 0) {
        payload['totalChargedHTG'] = totalOverride;
      }
      final endpoints = <String>[
        '/api/pos/external-payments/record',
        '/api/reseller/external-payments',
        '/api/ledger/external-payment',
      ];
      Map<String, dynamic>? data;
      String? lastErr;
      try {
        final result = await _api.postOnce(
          endpoints: endpoints,
          body: payload,
          idempotencyKey: idempotencyKey,
        );
        data = result.body;
      } on SezaApiException catch (e) {
        lastErr = e.message;
      }
      if (data == null) {
        _toast(lastErr ?? 'Paiement externe non enregistre.');
        await FeedbackFX.fail();
        return;
      }

      final fee =
          (data['platformFeeHTG'] as num?)?.toDouble() ??
          feeOverride ??
          amount * _externalWalletPlatformFeeRate;
      final total =
          (data['totalChargedHTG'] as num?)?.toDouble() ??
          totalOverride ??
          amount + fee;
      final txnId = (data['txnId'] ?? data['id'] ?? reference).toString();
      final now = DateTime.now();
      _lastReceipt = {
        'agentName': widget.agentName,
        'msisdn': customer.replaceAll(RegExp(r'\D'), ''),
        'operatorName': '$label Payment',
        'amountHTG': total.toStringAsFixed(0),
        'clientAmountHTG': amount.toStringAsFixed(0),
        'txnId': txnId,
        'status': 'SUCCESS',
        'createdAt': now.toIso8601String(),
      };
      _upsertRecentHistoryTx({
        'id': txnId,
        'tx_kind': 'EXTERNAL_PAYMENT',
        'source_table': 'external_payments',
        'payment_method': rail,
        'provider': label,
        'agent_name': widget.agentName,
        'msisdn': customer,
        'phone': customer,
        'operator_name': '$label Payment',
        'status': 'SUCCESS',
        'amount_htg': total,
        'client_amount_htg': amount,
        'sent_amount_htg': amount,
        'fee_htg': fee,
        'margin_htg': fee,
        'reference': reference,
        'transaction_type': saleType,
        'notes': notes,
        'created_at': now.toIso8601String(),
        'created_ts': now.millisecondsSinceEpoch ~/ 1000,
      });

      if (action == 'share') {
        await _shareReceipt();
      } else if (action != 'save') {
        try {
          await _printReceipt();
        } catch (_) {
          _toast('Paiement enregistre, mais impression echouee.');
        }
      }
      await FeedbackFX.success();
      await _loadDashboard();
    } on TimeoutException {
      _toast('Timeout enregistrement paiement externe.');
      await FeedbackFX.fail();
    } catch (_) {
      _toast('Erreur reseau paiement externe.');
      await FeedbackFX.fail();
    } finally {
      if (mounted) setState(() => _recordingExternalPayment = false);
    }
  }

  Future<void> _recordExternalPaymentManual(
    _PosSalePaymentMethod method,
  ) async {
    if (_recordingExternalPayment) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    _externalAmountController.clear();
    _externalCustomerController.clear();
    _externalReferenceController.clear();
    _externalNotesController.clear();
    _externalTransactionType = 'external_payment';
    final label = _salePaymentLabel(method);
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        var transactionType = 'external_payment';
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFFF8FAFC),
            title: Text(
              'Record $label Payment',
              style: posTitle.copyWith(color: const Color(0xFF0F172A)),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _externalAmountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount HTG',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _externalCustomerController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Customer phone',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _externalReferenceController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Reference ID',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: transactionType,
                    decoration: const InputDecoration(
                      labelText: 'Transaction type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'external_payment',
                        child: Text('External payment'),
                      ),
                      DropdownMenuItem(
                        value: 'wallet_funding',
                        child: Text('Wallet funding'),
                      ),
                      DropdownMenuItem(value: 'topup', child: Text('Topup')),
                      DropdownMenuItem(value: 'esim', child: Text('eSIM')),
                      DropdownMenuItem(
                        value: 'bill_payment',
                        child: Text('Bill payment'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setDialogState(() => transactionType = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _externalNotesController,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'This records the external wallet payment in Seza, deducts the platform fee from the vendor wallet, creates a receipt, and updates dashboard history.',
                    style: posTiny.copyWith(color: const Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  _externalTransactionType = transactionType;
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Record Payment'),
              ),
            ],
          ),
        );
      },
    );
    if (ok != true) return;

    final amount = double.tryParse(
      _externalAmountController.text.trim().replaceAll(',', '.'),
    );
    final reference = _externalReferenceController.text.trim();
    final customer = _externalCustomerController.text.trim();
    if (amount == null || amount <= 0 || reference.isEmpty) {
      _toast('Montant ou reference invalide.');
      await FeedbackFX.fail();
      return;
    }

    await _recordExternalPaymentConfirmed(
      method: method,
      amount: amount,
      customer: customer,
      reference: reference,
      saleType: _externalTransactionType,
      notes: _externalNotesController.text.trim(),
      action: 'print',
    );
  }

  Future<void> _printReceipt() async {
    if (_lastReceipt == null) return;
    final r = _lastReceipt!;
    final receipt = SezaReceipt(
      businessName: (_businessName ?? '').trim(),
      accountLabel: 'Compte-Entreprise',
      createdAt:
          DateTime.tryParse((r['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      agentName: r['agentName'] ?? widget.agentName,
      resellerId: widget.resellerId,
      accessCode: widget.accessCode,
      msisdn: r['msisdn'] ?? '',
      operatorName: r['operatorName'] ?? '—',
      clientAmountHTG:
          double.tryParse(
            (r['clientAmountHTG'] ?? r['amountHTG'] ?? '').toString(),
          ) ??
          0,
      sentAmountHTG: double.tryParse((r['amountHTG'] ?? '').toString()),
      receivedAmountHTG: double.tryParse(
        (r['clientAmountHTG'] ?? r['amountHTG'] ?? '').toString(),
      ),
      txnId: r['txnId'] ?? '',
      status: r['status'] ?? 'SUCCESS',
    );
    final printed = await SezaThermalPrinter.printReceipt(receipt);
    if (!printed) {
      throw Exception(
        SezaThermalPrinter.lastError ?? 'POS printer unavailable',
      );
    }
  }

  Future<void> _printReceiptFromHistoryTx(Map<String, dynamic> txn) async {
    final rawMsisdn =
        (txn['msisdn'] ??
                txn['phone'] ??
                txn['payer_phone'] ??
                txn['customer_phone'] ??
                '')
            .toString()
            .trim();
    final digitsOnly = rawMsisdn.replaceAll(RegExp(r'\D'), '');
    final msisdn = () {
      if (digitsOnly.length == 8) return '509$digitsOnly';
      if (digitsOnly.length == 11 && digitsOnly.startsWith('509')) {
        return digitsOnly;
      }
      if (rawMsisdn.startsWith('+') && rawMsisdn.length > 1) {
        return rawMsisdn.replaceAll('+', '');
      }
      return digitsOnly;
    }();

    final sentAmount =
        _pickNum(txn, const [
          'sent_amount_htg',
          'sentAmountHTG',
          'net_htg',
          'netAmountHTG',
          'client_amount_htg',
          'clientAmountHTG',
          'amount_htg',
          'amountHTG',
        ]) ??
        0;
    final clientAmount =
        _pickNum(txn, const [
          'amount_htg',
          'amountHTG',
          'client_amount_htg',
          'clientAmountHTG',
          'received_amount_htg',
          'receivedAmountHTG',
          'net_htg',
          'netAmountHTG',
          'sent_amount_htg',
          'sentAmountHTG',
        ]) ??
        sentAmount;

    final createdTs =
        _planNum(txn['created_ts'] ?? txn['createdTs'] ?? txn['timestamp']) ??
        0;
    DateTime createdAt;
    if (createdTs > 0) {
      final ms = createdTs > 9999999999
          ? createdTs.toInt()
          : (createdTs * 1000).toInt();
      createdAt = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
    } else {
      createdAt =
          DateTime.tryParse(
            (txn['created_at'] ?? txn['createdAt'] ?? '').toString(),
          )?.toLocal() ??
          DateTime.now();
    }

    final receipt = SezaReceipt(
      businessName: (_businessName ?? '').trim(),
      accountLabel: 'Compte-Entreprise',
      createdAt: createdAt,
      agentName: (txn['agent_name'] ?? txn['agentName'] ?? widget.agentName)
          .toString(),
      resellerId: widget.resellerId,
      accessCode: widget.accessCode,
      msisdn: msisdn,
      operatorName:
          (txn['operator_name'] ??
                  txn['operatorName'] ??
                  txn['source'] ??
                  txn['provider'] ??
                  '—')
              .toString(),
      clientAmountHTG: clientAmount,
      sentAmountHTG: sentAmount,
      receivedAmountHTG: clientAmount,
      txnId: (txn['id'] ?? txn['txnId'] ?? txn['transactionId'] ?? '')
          .toString(),
      status: (txn['status'] ?? 'SUCCESS').toString(),
    );
    final printed = await SezaThermalPrinter.printReceipt(receipt);
    if (!printed) {
      throw Exception(
        SezaThermalPrinter.lastError ?? 'POS printer unavailable',
      );
    }
  }

  String _fmtDate(dynamic raw) {
    final parsed = DateTime.tryParse((raw ?? '').toString());
    return (parsed ?? DateTime.now()).toLocal().toString();
  }

  String _fmtHtgChip(num raw) {
    final v = raw.toDouble();
    return v % 1 == 0
        ? '${v.toStringAsFixed(0)} HTG'
        : '${v.toStringAsFixed(2)} HTG';
  }

  double? _pickNum(Map<String, dynamic> data, List<String> keys) {
    for (final k in keys) {
      final v = data[k];
      if (v is num) return v.toDouble();
      final p = double.tryParse((v ?? '').toString());
      if (p != null) return p;
    }
    return null;
  }

  double _extractReceivedAmount(Map<String, dynamic> data, double sentAmount) {
    final direct = _pickNum(data, const [
      'clientAmountHTG',
      'client_amount_htg',
      'receivedAmountHTG',
      'received_amount_htg',
      'amountReceivedHTG',
      'amount_received_htg',
      'netAmountHTG',
      'net_amount_htg',
      'finalAmountHTG',
      'final_amount_htg',
    ]);
    if (direct != null && direct > 0) return direct;

    final fee = _pickNum(data, const [
      'feeHTG',
      'fee_htg',
      'chargeHTG',
      'charge_htg',
      'providerFeeHTG',
      'provider_fee_htg',
      'deductionHTG',
      'deduction_htg',
    ]);
    if (fee != null && fee > 0 && sentAmount > fee) {
      return sentAmount - fee;
    }
    return sentAmount;
  }

  String _historyIdentity(Map<String, dynamic> tx) {
    final id = (tx['id'] ?? tx['txnId'] ?? tx['transactionId'] ?? '')
        .toString()
        .trim();
    if (id.isNotEmpty) return 'id:$id';

    final msisdn = (tx['msisdn'] ?? tx['phone'] ?? '').toString().trim();
    final createdTs = (_planNum(tx['created_ts']) ?? 0).toStringAsFixed(0);
    final amount = (_planNum(tx['amount_htg'] ?? tx['amountHTG']) ?? 0)
        .toStringAsFixed(2);
    final kind = _txKind(tx);
    return '$kind|$msisdn|$amount|$createdTs';
  }

  void _upsertRecentHistoryTx(Map<String, dynamic> tx) {
    if (!mounted) return;
    setState(() {
      final rows = _recent
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
      final newKey = _historyIdentity(tx);
      rows.removeWhere((r) => _historyIdentity(r) == newKey);
      rows.insert(0, tx);
      _recent = rows;
    });
  }

  Map<String, dynamic> _buildLocalTopupHistoryTx({
    required String msisdn,
    required String operatorName,
    required double amountHTG,
    required double netHTG,
    required String productType,
    String status = 'SUCCESS',
    String? provider,
    String? paymentLabel,
  }) {
    final now = DateTime.now();
    final margin = amountHTG > netHTG ? (amountHTG - netHTG) : 0.0;
    return {
      'id': 'local_${now.millisecondsSinceEpoch}',
      'tx_kind': 'TOPUP',
      'source_table': 'topups',
      'product_type': productType,
      'agent_name': widget.agentName,
      'msisdn': msisdn,
      'phone': msisdn,
      'operator_name': operatorName,
      'provider': (provider ?? '').trim(),
      'payment_label': (paymentLabel ?? '').trim(),
      'payment_method': (paymentLabel ?? '').trim().toLowerCase(),
      'status': status,
      'amount_htg': amountHTG,
      'client_amount_htg': netHTG,
      'sent_amount_htg': netHTG,
      'net_htg': netHTG,
      'fee_htg': margin,
      'margin_htg': margin,
      'created_at': now.toIso8601String(),
      'created_ts': now.millisecondsSinceEpoch ~/ 1000,
    };
  }

  String _txUpper(dynamic v) => (v ?? '').toString().trim().toUpperCase();

  String _txLower(dynamic v) => (v ?? '').toString().trim().toLowerCase();

  String _txKind(Map<String, dynamic> t) {
    final k = _txUpper(t['tx_kind']);
    if (k.isNotEmpty) return k;

    final sourceTable = _txLower(t['source_table']);
    if (sourceTable == 'wallet_recharges') return 'MONCASH_DEPOSIT';
    if (sourceTable == 'topups') return 'TOPUP';
    if (sourceTable == 'external_payments') return 'EXTERNAL_PAYMENT';
    if (sourceTable == 'moncash_cashouts') return 'MONCASH_CASHOUT';

    final provider = _txLower(t['provider']);
    if (_txLower(t['payment_method']) == 'natcash' ||
        _txLower(t['payment_method']) == 'moncash') {
      return 'EXTERNAL_PAYMENT';
    }
    if (provider.contains('moncash')) return 'MONCASH_DEPOSIT';
    return 'TOPUP';
  }

  String _txProductType(Map<String, dynamic> t) {
    final p = _txLower(
      t['product_type'] ??
          t['productType'] ??
          t['service_type'] ??
          t['serviceType'],
    );
    final hint = [
      p,
      _txLower(t['source']),
      _txLower(t['plan_name']),
      _txLower(t['planName']),
      _txLower(t['bundle_name']),
      _txLower(t['bundleName']),
      _txLower(t['description']),
      _txLower(t['notes']),
      _txLower(t['reference']),
    ].join(' ');
    if (hint.contains('data') ||
        hint.contains('bundle') ||
        hint.contains('internet') ||
        hint.contains('forfait')) {
      return 'data';
    }
    return 'airtime';
  }

  bool _isDataTopupTx(Map<String, dynamic> t) {
    return _txKind(t) == 'TOPUP' && _txProductType(t) == 'data';
  }

  bool _isAirtimeTopupTx(Map<String, dynamic> t) {
    return _txKind(t) == 'TOPUP' && _txProductType(t) != 'data';
  }

  bool _isExternalPaymentTx(Map<String, dynamic> t) {
    return _txKind(t) == 'EXTERNAL_PAYMENT';
  }

  Widget _historyTxTile(Map<String, dynamic> t) {
    final rawMsisdn =
        (t['msisdn'] ??
                t['phone'] ??
                t['payer_phone'] ??
                t['customer_phone'] ??
                '')
            .toString()
            .trim();
    final digitsOnly = rawMsisdn.replaceAll(RegExp(r'\D'), '');
    final phoneLabel = () {
      if (digitsOnly.length == 8) return '+509$digitsOnly';
      if (digitsOnly.length == 11 && digitsOnly.startsWith('509')) {
        return '+$digitsOnly';
      }
      if (rawMsisdn.startsWith('+') && rawMsisdn.length > 1) return rawMsisdn;
      if (digitsOnly.isNotEmpty) return '+$digitsOnly';
      return '—';
    }();

    final status = _txUpper(t['status']);
    final ok =
        status.contains('SUCCESS') ||
        status.contains('CONFIRMED') ||
        status.contains('PAID') ||
        status.contains('COMPLETED');

    final amountNum = _pickNum(t, const [
      'amount_htg',
      'amountHTG',
      'client_amount_htg',
      'clientAmountHTG',
      'sent_amount_htg',
      'sentAmountHTG',
      'net_htg',
      'netAmountHTG',
    ]);
    final sentNum = _pickNum(t, const [
      'sent_amount_htg',
      'sentAmountHTG',
      'net_htg',
      'netAmountHTG',
      'client_amount_htg',
      'clientAmountHTG',
      'amount_htg',
      'amountHTG',
    ]);
    final profitNumRaw = _pickNum(t, const [
      'fee_htg',
      'feeHTG',
      'margin_htg',
      'marginHTG',
      'profit_htg',
      'profitHTG',
    ]);
    final profitNum =
        profitNumRaw ??
        ((amountNum != null && sentNum != null && amountNum > sentNum)
            ? (amountNum - sentNum)
            : 0.0);

    final createdTs =
        _planNum(t['created_ts'] ?? t['createdTs'] ?? t['timestamp']) ?? 0;
    DateTime createdAt;
    if (createdTs > 0) {
      final ms = createdTs > 9999999999
          ? createdTs.toInt()
          : (createdTs * 1000).toInt();
      createdAt = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
    } else {
      createdAt =
          DateTime.tryParse(
            (t['created_at'] ?? t['createdAt'] ?? '').toString(),
          )?.toLocal() ??
          DateTime.now();
    }

    String two(int v) => v.toString().padLeft(2, '0');
    final createdAtText =
        '${two(createdAt.day)}/${two(createdAt.month)}/${createdAt.year}, '
        '${two(createdAt.hour)}:${two(createdAt.minute)}:${two(createdAt.second)}';

    final amountText = amountNum == null ? '—' : _fmtHtgChip(amountNum);
    final sentText = sentNum == null ? '—' : _fmtHtgChip(sentNum);
    final sentChipText = sentNum == null ? amountText : _fmtHtgChip(sentNum);
    final profitText = '${profitNum.toStringAsFixed(2)} HTG';
    final isDataTx = _isDataTopupTx(t);
    final isExternalTx = _isExternalPaymentTx(t);
    final typeLabel = isExternalTx
        ? _salePaymentLabel(
            _txLower(t['payment_method']) == 'natcash'
                ? _PosSalePaymentMethod.natcash
                : _PosSalePaymentMethod.moncash,
          )
        : isDataTx
        ? 'DATA'
        : 'TOPUP';
    final typeColor = isExternalTx
        ? const Color(0xFFFBBF24)
        : isDataTx
        ? const Color(0xFF38BDF8)
        : const Color(0xFF86EFAC);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1020),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: stroke),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: typeColor.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    typeLabel,
                    style: posTiny.copyWith(color: typeColor),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$phoneLabel\n• $amountText',
                  style: posText.copyWith(color: ink),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  '· $createdAtText · Envoyé: $sentText · Profit: $profitText',
                  style: posTiny.copyWith(color: muted2, height: 1.25),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF172554),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFF1D4ED8)),
                ),
                child: Text(
                  sentChipText,
                  style: const TextStyle(
                    color: Color(0xFFBFDBFE),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: ok ? const Color(0xFF052E1A) : const Color(0xFF3F0D0D),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: ok
                        ? const Color(0xFF166534)
                        : const Color(0xFF7F1D1D),
                  ),
                ),
                child: Text(
                  ok ? 'SUCCESS' : (status.isEmpty ? 'PENDING' : status),
                  style: TextStyle(
                    color: ok
                        ? const Color(0xFF86EFAC)
                        : const Color(0xFFFCA5A5),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _tinyOrangeButton(
                onTap: () async {
                  try {
                    await _printReceiptFromHistoryTx(t);
                  } catch (e) {
                    _toast(
                      'Impossible d’imprimer ce reçu: ${e.toString().replaceFirst("Exception: ", "")}',
                    );
                  }
                },
                child: const Icon(Icons.print, color: Colors.white, size: 16),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _historySection(
    String title,
    List<Map<String, dynamic>> rows, {
    required String emptyText,
    required Color color,
    required IconData icon,
    int maxItems = 6,
  }) {
    final shown = rows.take(maxItems).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0A1020),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.55)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: posText.copyWith(color: color)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: color.withValues(alpha: 0.45)),
                    ),
                    child: Text(
                      '${rows.length}',
                      style: posTiny.copyWith(color: color),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                Text(emptyText, style: posTiny.copyWith(color: muted2))
              else
                ...shown.map(_historyTxTile),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _shareReceipt() async {
    if (_lastReceipt == null) return;
    final r = _lastReceipt!;
    final pdfBytes = await ReceiptService.buildPdf(
      title: "Compte-Entreprise",
      agentName: r['agentName'] ?? widget.agentName,
      msisdn: r['msisdn'] ?? '',
      operatorName: r['operatorName'] ?? '—',
      amountHTG: r['amountHTG'] ?? '—',
      createdAt: r['createdAt'] ?? '',
    );
    await ReceiptService.sharePdf(
      bytes: pdfBytes,
      filename: "recu_${DateTime.now().millisecondsSinceEpoch}.pdf",
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE4E6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: Text(
        text,
        style: posTiny.copyWith(color: const Color(0xFF9F1239)),
      ),
    );
  }

  Widget _statusBox({required String text, required bool ok}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFF052E1A) : const Color(0xFF2A1B00),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: stroke),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.warning_amber_rounded,
            color: ok ? const Color(0xFF86EFAC) : const Color(0xFFF59E0B),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: posSmall.copyWith(
                color: ok ? const Color(0xFFD1FAE5) : const Color(0xFFFDE68A),
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickAmountChip(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFE8EAEE),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF374151),
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _orangeButton({required VoidCallback? onTap, required Widget child}) {
    final enabled = onTap != null;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          splashColor: const Color(0x33FFFFFF),
          highlightColor: const Color(0x1AFFFFFF),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [moncashOrange, orange2],
              ),
              boxShadow: enabled
                  ? const [
                      BoxShadow(
                        color: Color(0x66F97316),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ]
                  : const [],
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }

  Widget _tinyOrangeButton({
    required VoidCallback? onTap,
    required Widget child,
  }) {
    final enabled = onTap != null;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          splashColor: const Color(0x30FFFFFF),
          highlightColor: const Color(0x18FFFFFF),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(colors: [moncashOrange, orange2]),
              boxShadow: enabled
                  ? const [
                      BoxShadow(
                        color: Color(0x55F97316),
                        blurRadius: 14,
                        offset: Offset(0, 6),
                      ),
                    ]
                  : const [],
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }

  Widget _topupCard() {
    return _cardShell(
      child: Form(
        key: _topupFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Nouvelle recharge (Haiti)'),
            Text('Topup', style: posTitle.copyWith(color: moncashOrange)),
            const SizedBox(height: 6),
            Text(
              'Recharge mobile depuis votre wallet revendeur.',
              style: posSmall.copyWith(color: muted),
            ),
            const SizedBox(height: 14),
            Text('Pays', style: posSmall.copyWith(color: muted)),
            const SizedBox(height: 6),
            TextFormField(
              initialValue: 'Haïti (HTG)',
              readOnly: true,
              style: posText.copyWith(color: ink),
              decoration: _inputDeco(''),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 16,
                  color: moncashOrange,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Available balance: ${_balanceHTG.toStringAsFixed(2)} HTG',
                    style: posSmall.copyWith(color: moncashOrange),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Numéro client', style: posSmall.copyWith(color: muted)),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 82,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1020),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: stroke),
                  ),
                  child: Text('+509', style: posText.copyWith(color: ink)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _phone8Controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    style: posText.copyWith(color: ink),
                    decoration: _inputDeco('8 chiffres'),
                    validator: (v) {
                      final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      if (d.isEmpty) return 'Obligatoire';
                      if (d.length < 8) return '8 chiffres requis';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Auto-détection activée après 8 chiffres.',
              style: posTiny.copyWith(color: moncashOrange),
            ),
            if (_detecting)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Détection réseau en cours…',
                  style: posTiny.copyWith(color: moncashOrange),
                ),
              ),
            const SizedBox(height: 8),
            if (_operatorName != null)
              Text(
                _minAmount != null
                    ? 'Réseau: $_operatorName (min client ${_minAmount!.toStringAsFixed(0)} HTG)'
                    : 'Réseau: $_operatorName',
                style: posSmall.copyWith(color: const Color(0xFF86EFAC)),
              ),
            const SizedBox(height: 12),
            Text(
              'Montant recharge (HTG)',
              style: posSmall.copyWith(color: muted),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: posText.copyWith(color: ink),
              decoration: _inputDeco('Montant'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Obligatoire' : null,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _quickAmountChip('100 HTG', () => _pickAmount(100)),
                _quickAmountChip('150 HTG', () => _pickAmount(150)),
                _quickAmountChip('250 HTG', () => _pickAmount(250)),
                _quickAmountChip('500 HTG', () => _pickAmount(500)),
              ],
            ),
            const SizedBox(height: 14),
            _orangeButton(
              onTap: (_sendingTopup || _paymentFlowBusy) ? null : _submitTopup,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_sendingTopup || _paymentFlowBusy)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else
                    const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  const SizedBox(width: 10),
                  Text(
                    'Envoyer la recharge',
                    style: posText.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_topupError != null) _statusBox(text: _topupError!, ok: false),
            if (_topupOk != null) ...[
              const SizedBox(height: 10),
              _statusBox(text: _topupOk!, ok: true),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _orangeButton(
                      onTap: (_lastReceipt == null) ? null : _printReceipt,
                      child: Text(
                        'Imprimer reçu',
                        style: posText.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _orangeButton(
                      onTap: (_lastReceipt == null) ? null : _shareReceipt,
                      child: Text(
                        'Partager reçu',
                        style: posText.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dataCard() {
    final visiblePlanOptions = _dataPlanOptions.toList();
    final activeFilter = _normalizeProviderKey(
      _dataProviderFilter,
      fallback: 'all',
    );
    if (activeFilter == 'ding' || activeFilter == 'reloadly') {
      visiblePlanOptions.removeWhere(
        (plan) =>
            _normalizeProviderKey(plan['provider'], fallback: '') !=
            activeFilter,
      );
    }

    double planDataMbForSort(Map<String, dynamic> plan) {
      final direct = _planNum(plan['dataMeasureMB']);
      if (direct != null && direct > 0) return direct;
      final raw = _planSizeLabel(
        plan,
      ).trim().toUpperCase().replaceAll(',', '.');
      if (raw.isEmpty) return -1;
      final m = RegExp(r'([0-9]+(?:\.[0-9]+)?)\s*(GB|MB)').firstMatch(raw);
      if (m == null) return -1;
      final value = double.tryParse(m.group(1)!);
      if (value == null || value <= 0) return -1;
      return m.group(2) == 'GB' ? value * 1024 : value;
    }

    int byPlanOrder(Map<String, dynamic> a, Map<String, dynamic> b) {
      final amtA = (a['amountHTG'] as num?)?.toDouble() ?? 0;
      final amtB = (b['amountHTG'] as num?)?.toDouble() ?? 0;
      if (amtA != amtB) return amtA.compareTo(amtB);

      final dataA = planDataMbForSort(a);
      final dataB = planDataMbForSort(b);
      final hasDataA = dataA > 0;
      final hasDataB = dataB > 0;
      if (hasDataA != hasDataB) return hasDataA ? -1 : 1;
      if (hasDataA && dataA != dataB) return dataA.compareTo(dataB);
      final rankA = _isPlanMarkedPopular(a) ? 0 : 1;
      final rankB = _isPlanMarkedPopular(b) ? 0 : 1;
      if (rankA != rankB) return rankA.compareTo(rankB);
      return _planTitleLabel(a).compareTo(_planTitleLabel(b));
    }

    visiblePlanOptions.sort(byPlanOrder);
    final popularIndex = visiblePlanOptions.isEmpty
        ? -1
        : (() {
            final idx = visiblePlanOptions.indexWhere(_isPlanMarkedPopular);
            return idx >= 0 ? idx : 0;
          })();
    final hasDataPhone = _dataPhone8Digits().length >= 8;

    return _cardShell(
      child: Form(
        key: _dataFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Nouvelle recharge data (Haiti)'),
            Text(
              'Recharge Data',
              style: posTitle.copyWith(color: moncashOrange),
            ),
            const SizedBox(height: 6),
            Text(
              'Recharge internet depuis votre wallet revendeur.',
              style: posSmall.copyWith(color: muted),
            ),
            if (!const bool.fromEnvironment('dart.vm.product'))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'API: $apiBase',
                  style: posTiny.copyWith(color: const Color(0xFF94A3B8)),
                ),
              ),
            const SizedBox(height: 14),
            Text('Pays', style: posSmall.copyWith(color: muted)),
            const SizedBox(height: 6),
            TextFormField(
              initialValue: 'Haïti (HTG)',
              readOnly: true,
              style: posText.copyWith(color: ink),
              decoration: _inputDeco(''),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 16,
                  color: moncashOrange,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Available balance: ${_balanceHTG.toStringAsFixed(2)} HTG',
                    style: posSmall.copyWith(color: moncashOrange),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Numéro client', style: posSmall.copyWith(color: muted)),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 82,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1020),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: stroke),
                  ),
                  child: Text('+509', style: posText.copyWith(color: ink)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _dataPhone8Controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    style: posText.copyWith(color: ink),
                    decoration: _inputDeco('8 chiffres'),
                    validator: (v) {
                      final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      if (d.isEmpty) return 'Obligatoire';
                      if (d.length < 8) return '8 chiffres requis';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Après 8 chiffres: détection réseau + plans data Ding automatiques.',
              style: posTiny.copyWith(color: moncashOrange),
            ),
            if (_detectingData)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Détection réseau en cours…',
                  style: posTiny.copyWith(color: moncashOrange),
                ),
              ),
            const SizedBox(height: 8),
            if (_dataOperatorName != null)
              Text(
                _dataMinAmount != null
                    ? 'Réseau: $_dataOperatorName (min client ${_dataMinAmount!.toStringAsFixed(0)} HTG)'
                    : 'Réseau: $_dataOperatorName',
                style: posSmall.copyWith(color: const Color(0xFF86EFAC)),
              ),
            const SizedBox(height: 12),
            if (!hasDataPhone)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Text(
                  'Entrez 8 chiffres pour afficher les plans internet/data disponibles.',
                  style: posTiny.copyWith(color: const Color(0xFF475569)),
                ),
              )
            else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      'Plans internet/data Ding disponibles',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: posSmall.copyWith(color: muted),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _tinyOrangeButton(
                    onTap: _loadingDataPlans
                        ? null
                        : () => _loadDataPlans(
                            msisdn: _dataFullMsisdn(),
                            operatorId: _dataOperatorId,
                            silentError: false,
                          ),
                    child: Text(
                      'Actualiser',
                      style: posTiny.copyWith(color: Colors.white),
                    ),
                  ),
                ],
              ),
              if (_dataSelectedProvider != null ||
                  _dataSelectedSizeLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _dataSelectedSizeLabel != null
                        ? _dataSelectedProvider == null
                              ? 'Plan sélectionné: ${_dataSelectedSizeLabel!}'
                              : 'Plan sélectionné: ${_dataSelectedSizeLabel!} • ${_providerLabel(_dataSelectedProvider!)}'
                        : 'Plan sélectionné: ${_providerLabel(_dataSelectedProvider!)}',
                    style: posTiny.copyWith(color: const Color(0xFF86EFAC)),
                  ),
                ),
              const SizedBox(height: 8),
              if (_loadingDataPlans)
                Text(
                  'Chargement des plans Data…',
                  style: posTiny.copyWith(color: moncashOrange),
                ),
              if (_dataPlansError != null && !_loadingDataPlans)
                Text(
                  _dataPlansError!,
                  style: posTiny.copyWith(color: const Color(0xFFFCA5A5)),
                ),
              const SizedBox(height: 6),
              if (visiblePlanOptions.isNotEmpty) ...[
                for (int i = 0; i < visiblePlanOptions.length && i < 35; i++)
                  _dataPlanOfferCard(
                    visiblePlanOptions[i],
                    isMostPopular: i == popularIndex,
                  ),
              ],
              if (visiblePlanOptions.isEmpty && !_loadingDataPlans) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Text(
                    'Aucun forfait data disponible pour ce numéro. Essayez Actualiser ou un autre numéro.',
                    style: posTiny.copyWith(color: const Color(0xFF475569)),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 14),
            _orangeButton(
              onTap: (_sendingData || _paymentFlowBusy)
                  ? null
                  : _submitDataTopup,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_sendingData || _paymentFlowBusy)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else
                    const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  const SizedBox(width: 10),
                  Text(
                    'Envoyer la data',
                    style: posText.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_dataError != null) _statusBox(text: _dataError!, ok: false),
            if (_dataOk != null) ...[
              const SizedBox(height: 10),
              _statusBox(text: _dataOk!, ok: true),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _orangeButton(
                      onTap: (_lastReceipt == null) ? null : _printReceipt,
                      child: Text(
                        'Imprimer reçu',
                        style: posText.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _orangeButton(
                      onTap: (_lastReceipt == null) ? null : _shareReceipt,
                      child: Text(
                        'Partager reçu',
                        style: posText.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _walletAndHistoryCard() {
    final profit24h = (_totalProfitHTG / 3).clamp(0, 999999);
    final profit7d = (_totalProfitHTG / 2).clamp(0, 999999);

    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PORTEFEUILLE REVENDEUR',
            style: posTiny.copyWith(color: muted, letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth > 520
                  ? (constraints.maxWidth - 10) / 2
                  : constraints.maxWidth;
              Widget railButton({
                required String label,
                required IconData icon,
                required VoidCallback? onTap,
              }) {
                return SizedBox(
                  width: itemWidth,
                  child: _orangeButton(
                    onTap: onTap,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: Colors.white, size: 19),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: posSmall.copyWith(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  railButton(
                    label: 'Pay with MonCash',
                    icon: Icons.account_balance_wallet_rounded,
                    onTap: _moncashLoading ? null : _moncashRequest,
                  ),
                  railButton(
                    label: 'Pay with Natcash',
                    icon: Icons.account_balance_rounded,
                    onTap: _fundWithNatcash,
                  ),
                  railButton(
                    label: 'Record MonCash Payment',
                    icon: Icons.receipt_long_rounded,
                    onTap: _recordingExternalPayment
                        ? null
                        : () => _recordExternalPaymentManual(
                            _PosSalePaymentMethod.moncash,
                          ),
                  ),
                  railButton(
                    label: 'Record Natcash Payment',
                    icon: Icons.fact_check_rounded,
                    onTap: _recordingExternalPayment
                        ? null
                        : () => _recordExternalPaymentManual(
                            _PosSalePaymentMethod.natcash,
                          ),
                  ),
                  railButton(
                    label: _overlayBubbleRunning
                        ? 'Stop Floating Receipt'
                        : 'Start Floating Receipt',
                    icon: Icons.picture_in_picture_alt_rounded,
                    onTap: _toggleOverlayReceiptBubble,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'HTG ${_balanceHTG.toStringAsFixed(2)}',
            style: const TextStyle(
              color: ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Solde revendeur interne: ${_balanceHTG.toStringAsFixed(2)} HTG.',
            style: posSmall.copyWith(color: muted),
          ),
          Text(
            'Commission cumulée: ${_totalProfitHTG.toStringAsFixed(2)} HTG.',
            style: posSmall.copyWith(color: muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _pill('+${profit24h.toStringAsFixed(2)} HTG / 24h'),
              _pill('+${profit7d.toStringAsFixed(2)} HTG / 7 j'),
            ],
          ),
          const SizedBox(height: 16),
          ...(() {
            final rows =
                _recent
                    .whereType<Map>()
                    .map((e) => e.cast<String, dynamic>())
                    .toList()
                  ..sort((a, b) {
                    final aTs = _planNum(a['created_ts']) ?? 0;
                    final bTs = _planNum(b['created_ts']) ?? 0;
                    return bTs.compareTo(aTs);
                  });
            final txRows = rows
                .where(
                  (r) =>
                      _isDataTopupTx(r) ||
                      _isAirtimeTopupTx(r) ||
                      _isExternalPaymentTx(r),
                )
                .toList();

            return <Widget>[
              _historySection(
                'TRANSACTIONS RÉCENTES',
                txRows,
                emptyText: 'Aucune transaction recente.',
                color: const Color(0xFF38BDF8),
                icon: Icons.receipt_long_rounded,
              ),
              const SizedBox(height: 14),
            ];
          })(),
          const SizedBox(height: 6),
          if (_dashError != null)
            Text(
              _dashError!,
              style: const TextStyle(
                color: Color(0xFFFCA5A5),
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    );
  }

  Widget _dataSendOverlay() {
    final successColor = _dataSendOverlaySuccess
        ? const Color(0xFF22C55E)
        : const Color(0xFFEF4444);
    final stateIcon = _dataSendOverlaySuccess
        ? Icons.check_circle_rounded
        : Icons.cancel_rounded;

    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: Container(
            width: 320,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _dataSendOverlayProcessing ? stroke : successColor,
                width: 1.4,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 22,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_dataSendOverlayProcessing)
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: moncashOrange,
                    ),
                  )
                else
                  Icon(stateIcon, color: successColor, size: 36),
                const SizedBox(height: 12),
                Text(
                  _dataSendOverlayTitle,
                  textAlign: TextAlign.center,
                  style: posTitle.copyWith(
                    color: _dataSendOverlayProcessing
                        ? moncashOrange
                        : successColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _dataSendOverlayMessage,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: posSmall.copyWith(color: ink, height: 1.35),
                ),
                if (!_dataSendOverlayProcessing) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Retour à l’écran Plans...',
                    textAlign: TextAlign.center,
                    style: posTiny.copyWith(color: muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _titleBlock() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: sheet,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: sheetBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.person, size: 16, color: Color(0xFF0F172A)),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.agentName,
                  style: const TextStyle(
                    color: sheetInk,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    letterSpacing: 0.18,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if ((_businessName ?? '').trim().isNotEmpty)
                  Text(
                    _businessName!,
                    style: const TextStyle(
                      color: Color(0xFF334155),
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      letterSpacing: 0.12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1).clamp(1.0, 1.6).toDouble();
    final hasBusinessName = (_businessName ?? '').trim().isNotEmpty;
    final appBarBottomHeight =
        (hasBusinessName ? 112.0 : 104.0) + ((textScale - 1.0) * 14.0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmExitToServices();
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: stroke),
                ),
                child: ClipOval(
                  child: Image.asset(
                    _logoAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const Icon(Icons.storefront, color: Color(0xFF10A5FF)),
                  ),
                ),
              ),
            ),
          ),
          titleSpacing: 12,
          title: Text(
            'Compte-Entreprise',
            style: posTitle.copyWith(color: moncashOrange),
          ),
          actions: [
            _serviceAiActionButton(
              context,
              serviceKey: 'topup',
              resellerId: widget.resellerId,
            ),
            IconButton(
              onPressed: _openBusinessProfile,
              icon: const Icon(Icons.store_rounded),
              tooltip: 'Profil entreprise',
            ),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton(
                onPressed: _confirmExitToServices,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: moncashOrange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                child: const Icon(Icons.grid_view_rounded, size: 16),
              ),
            ),
            IconButton(
              onPressed: _loadingDash ? null : _loadDashboard,
              icon: const Icon(Icons.refresh),
              tooltip: 'Rafraîchir',
            ),
          ],
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(appBarBottomHeight),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _titleBlock(),
                  ),
                ),
                Container(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TabBar(
                    controller: _tabs,
                    indicatorColor: primary,
                    labelColor: ink,
                    unselectedLabelColor: muted,
                    labelStyle: posSmall,
                    unselectedLabelStyle: posSmall,
                    tabs: const [
                      Tab(text: 'Recharge'),
                      Tab(text: 'Plans'),
                      Tab(text: 'Historique'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _loadDashboard,
              child: TabBarView(
                controller: _tabs,
                children: [
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                    children: [
                      _serviceAssistantSection(
                        context,
                        serviceKey: 'topup',
                        resellerId: widget.resellerId,
                        accentColor: moncashOrange,
                        backgroundColor: card,
                        borderColor: stroke,
                        titleColor: ink,
                        bodyColor: muted,
                      ),
                      const SizedBox(height: 12),
                      _topupCard(),
                      const SizedBox(height: 14),
                      if (_loadingDash)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(18),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                    ],
                  ),
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                    children: [
                      _serviceAssistantSection(
                        context,
                        serviceKey: 'topup',
                        resellerId: widget.resellerId,
                        accentColor: moncashOrange,
                        backgroundColor: card,
                        borderColor: stroke,
                        titleColor: ink,
                        bodyColor: muted,
                      ),
                      const SizedBox(height: 12),
                      _dataCard(),
                    ],
                  ),
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                    children: [
                      _serviceAssistantSection(
                        context,
                        serviceKey: 'topup',
                        resellerId: widget.resellerId,
                        accentColor: moncashOrange,
                        backgroundColor: card,
                        borderColor: stroke,
                        titleColor: ink,
                        bodyColor: muted,
                      ),
                      const SizedBox(height: 12),
                      _walletAndHistoryCard(),
                      const SizedBox(height: 14),
                      if (_loadingDash)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(18),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (_showDataSendOverlay) _dataSendOverlay(),
          ],
        ),
      ),
    );
  }
}
