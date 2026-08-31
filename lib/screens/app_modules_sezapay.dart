part of 'app_modules.dart';

class SezaPayZelleScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String accessCode;
  final String token;

  const SezaPayZelleScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    required this.accessCode,
    required this.token,
  });

  @override
  State<SezaPayZelleScreen> createState() => _SezaPayZelleScreenState();
}

class _SezaPayZelleScreenState extends State<SezaPayZelleScreen>
    with WidgetsBindingObserver {
  final String apiBase = SezaBackendConfig.apiBase;

  static const Color bg = Color(0xFF020617);
  static const Color card = Color(0xFF0B1220);
  static const Color stroke = Color(0xFF1E293B);
  static const Color ink = Color(0xFFE5E7EB);
  static const Color muted = Color(0xFF94A3B8);
  static const Color primary = Color(0xFF10A5FF);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color orange = Color(0xFFF97316);
  static const Color orange2 = Color(0xFFFB923C);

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

  final TextEditingController _expectedAmountController =
      TextEditingController();
  final TextEditingController _receiverNameController = TextEditingController();
  final TextEditingController _receiverPhoneController = TextEditingController();
  final TextEditingController _cashPayoutNoteController =
      TextEditingController();

  bool _loading = true;
  bool _sendingIntent = false;
  bool _polling = false;
  String? _error;
  String? _statusMessage;
  String _status = 'IDLE';
  String? _pendingIntentId;

  double _walletBalanceUsd = 0;
  String _depositCode = '';
  String _zelleEmail = '';
  String _zellePhone = '';
  List<String> _instructions = const [];
  List<Map<String, dynamic>> _transactions = const [];
  final Set<String> _payingTxIds = <String>{};

  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _expectedAmountController.dispose();
    _receiverNameController.dispose();
    _receiverPhoneController.dispose();
    _cashPayoutNoteController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingIntentId != null) {
      _pollStatus(silent: true);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: posText),
        backgroundColor: card,
      ),
    );
  }

  InputDecoration _inputDeco(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted, fontWeight: FontWeight.w800),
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
                colors: [orange, orange2],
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

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Réponse JSON invalide.'};
    } catch (_) {
      final snippet = resp.body.length > 140
          ? resp.body.substring(0, 140)
          : resp.body;
      return {
        'ok': false,
        'error': 'Réponse non-JSON (${resp.statusCode}): $snippet',
      };
    }
  }

  Future<Map<String, dynamic>?> _getFromEndpoints(
    List<String> endpoints, {
    Map<String, String>? query,
  }) async {
    String? lastError;
    for (final ep in endpoints) {
      try {
        final uri = Uri.parse('$apiBase$ep').replace(
          queryParameters: query == null || query.isEmpty ? null : query,
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode == 200 && data['ok'] == true) return data;
        lastError = (data['error'] ?? 'HTTP ${resp.statusCode} sur $ep')
            .toString();
      } catch (e) {
        lastError = 'Erreur réseau sur $ep: ${e.toString()}';
      }
    }
    if (!mounted) return null;
    setState(() => _error = lastError ?? 'Erreur de chargement.');
    return null;
  }

  Future<Map<String, dynamic>?> _postToEndpoints(
    List<String> endpoints, {
    required Map<String, dynamic> body,
  }) async {
    String? lastError;
    final payload = jsonEncode(body);
    for (final ep in endpoints) {
      try {
        final uri = Uri.parse('$apiBase$ep');
        final resp = await http
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode == 200 && data['ok'] == true) return data;
        lastError = (data['error'] ?? 'HTTP ${resp.statusCode} sur $ep')
            .toString();
      } catch (e) {
        lastError = 'Erreur réseau sur $ep: ${e.toString()}';
      }
    }
    if (!mounted) return null;
    setState(() => _error = lastError ?? 'Erreur de requête.');
    return null;
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      _pollStatus(silent: true);
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (mounted) setState(() => _polling = false);
  }

  String _fmtUsd(num value) => '\$${value.toStringAsFixed(2)}';

  String _cashPayoutStatusOf(Map<String, dynamic> tx) {
    return (tx['cashPayoutStatus'] ?? tx['cash_payout_status'] ?? 'PENDING')
        .toString()
        .trim()
        .toUpperCase();
  }

  bool _canCashPayout(Map<String, dynamic> tx) {
    final type = (tx['type'] ?? '').toString().trim().toLowerCase();
    final status = (tx['status'] ?? '').toString().trim().toUpperCase();
    final cashStatus = _cashPayoutStatusOf(tx);
    return type == 'deposit_zelle' &&
        status == 'COMPLETED' &&
        cashStatus != 'PAID';
  }

  Future<void> _markCashPaid(Map<String, dynamic> tx) async {
    final txId = (tx['transactionId'] ?? tx['transaction_id'] ?? '')
        .toString()
        .trim();
    if (txId.isEmpty) return;
    if (_payingTxIds.contains(txId)) return;

    setState(() {
      _payingTxIds.add(txId);
      _error = null;
    });

    final body = <String, dynamic>{
      'resellerId': widget.resellerId,
      'transactionId': txId,
      'agentName': widget.agentName,
      'cashierName': widget.agentName,
    };
    final receiverName = _receiverNameController.text.trim();
    final receiverPhone = _receiverPhoneController.text.trim();
    final note = _cashPayoutNoteController.text.trim();
    if (receiverName.isNotEmpty) body['receiverName'] = receiverName;
    if (receiverPhone.isNotEmpty) body['receiverPhone'] = receiverPhone;
    if (note.isNotEmpty) body['note'] = note;

    final data = await _postToEndpoints(
      const [
        '/api/pos/sezapay/cash-payout',
        '/api/reseller/sezapay/cash-payout',
        '/api/sezapay/cash-payout',
      ],
      body: body,
    );

    if (!mounted) return;
    setState(() => _payingTxIds.remove(txId));
    if (data == null) return;

    final amount =
        (data['amountUSD'] as num?)?.toDouble() ??
        (tx['amountUSD'] as num?)?.toDouble() ??
        0;
    _toast(
      amount > 0
          ? 'Cash payout recorded: ${_fmtUsd(amount)}'
          : 'Cash payout recorded.',
    );
    await _loadAll(silent: true);
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final config = await _getFromEndpoints(
      const [
        '/api/pos/sezapay/zelle/config',
        '/api/reseller/sezapay/zelle/config',
        '/api/sezapay/zelle/config',
      ],
      query: {
        'resellerId': widget.resellerId,
        'agentName': widget.agentName,
      },
    );
    if (config == null) {
      if (mounted && !silent) setState(() => _loading = false);
      return;
    }

    final wallet = await _getFromEndpoints(
      const [
        '/api/pos/sezapay/wallet',
        '/api/reseller/sezapay/wallet',
        '/api/sezapay/wallet',
      ],
      query: {'resellerId': widget.resellerId},
    );
    if (wallet == null) {
      if (mounted && !silent) setState(() => _loading = false);
      return;
    }

    final zelle = (config['zelle'] is Map)
        ? (config['zelle'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final instructionsRaw = zelle['instructions'];
    final instructions = (instructionsRaw is List)
        ? instructionsRaw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    final pending = (wallet['pendingIntent'] is Map)
        ? (wallet['pendingIntent'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final pendingStatus =
        (pending['status'] ?? '').toString().trim().toUpperCase();
    final pendingId = (pending['intentId'] ?? '').toString().trim();

    final txRows = (wallet['transactions'] is List)
        ? (wallet['transactions'] as List)
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList()
        : <Map<String, dynamic>>[];

    if (!mounted) return;
    setState(() {
      _walletBalanceUsd =
          (wallet['walletBalanceUSD'] as num?)?.toDouble() ??
          (_walletBalanceUsd);
      _depositCode = (zelle['depositCode'] ?? wallet['depositCode'] ?? '')
          .toString();
      _zelleEmail = (zelle['businessEmail'] ?? '').toString();
      _zellePhone = (zelle['businessPhone'] ?? '').toString();
      _instructions = instructions;
      _transactions = txRows;
      _pendingIntentId = pendingId.isEmpty ? null : pendingId;
      _status = pendingStatus.isEmpty ? 'IDLE' : pendingStatus;
      _loading = false;
      _error = null;
    });

    if (_pendingIntentId != null && _status == 'WAITING_CONFIRMATION') {
      setState(() {
        _polling = true;
        _statusMessage = 'Waiting for confirmation from Zelle/bank feed...';
      });
      _startPolling();
      await _pollStatus(silent: true);
    } else {
      _stopPolling();
    }
  }

  Future<void> _createIntent() async {
    setState(() {
      _sendingIntent = true;
      _error = null;
    });

    final expected = double.tryParse(
      _expectedAmountController.text.trim().replaceAll(',', '.'),
    );
    final body = <String, dynamic>{
      'resellerId': widget.resellerId,
      'agentName': widget.agentName,
    };
    if (expected != null && expected > 0) {
      body['expectedAmountUSD'] = expected;
    }

    final data = await _postToEndpoints(
      const [
        '/api/pos/sezapay/zelle/intent',
        '/api/reseller/sezapay/zelle/intent',
        '/api/sezapay/zelle/intent',
      ],
      body: body,
    );

    if (data == null) {
      if (mounted) setState(() => _sendingIntent = false);
      return;
    }

    final intent = (data['intent'] is Map)
        ? (data['intent'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final intentId = (intent['intentId'] ?? '').toString().trim();
    if (!mounted) return;
    setState(() {
      _sendingIntent = false;
      _pendingIntentId = intentId.isEmpty ? null : intentId;
      _status = (data['status'] ?? 'WAITING_CONFIRMATION')
          .toString()
          .trim()
          .toUpperCase();
      _statusMessage = _status == 'WAITING_CONFIRMATION'
          ? 'Waiting for confirmation from Zelle/bank feed...'
          : (data['message'] ?? '').toString();
      _polling = _status == 'WAITING_CONFIRMATION';
    });
    if (_status == 'WAITING_CONFIRMATION') {
      _startPolling();
      await _pollStatus(silent: true);
    }
  }

  Future<void> _pollStatus({bool silent = false}) async {
    final intentId = _pendingIntentId;
    if (intentId == null || intentId.isEmpty) return;
    final data = await _getFromEndpoints(
      [
        '/api/pos/sezapay/zelle/status/$intentId',
        '/api/reseller/sezapay/zelle/status/$intentId',
        '/api/sezapay/zelle/status/$intentId',
      ],
      query: {'resellerId': widget.resellerId},
    );
    if (data == null) return;

    final status = (data['status'] ?? '').toString().trim().toUpperCase();
    final tx = (data['transaction'] is Map)
        ? (data['transaction'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final amount = (tx['amountUSD'] as num?)?.toDouble() ?? 0;

    if (!mounted) return;
    setState(() {
      _status = status;
      _walletBalanceUsd =
          (data['walletBalanceUSD'] as num?)?.toDouble() ?? _walletBalanceUsd;
      if (status == 'COMPLETED') {
        _polling = false;
      _statusMessage = amount > 0
            ? 'Deposit confirmed: ${_fmtUsd(amount)} credited. You can pay cash to receiver.'
            : 'Deposit confirmed and wallet credited. You can pay cash to receiver.';
      } else if (status == 'EXPIRED') {
        _polling = false;
        _statusMessage = 'Intent expired. Tap "I Sent the Money" again.';
      } else {
        _polling = true;
        if (!silent || _statusMessage == null || _statusMessage!.isEmpty) {
          _statusMessage = 'Waiting for confirmation from Zelle/bank feed...';
        }
      }
    });

    if (status == 'COMPLETED' || status == 'EXPIRED') {
      _stopPolling();
      await _loadAll(silent: true);
    }
  }

  Widget _infoLine({
    required String label,
    required String value,
    required VoidCallback onCopy,
  }) {
    final shown = value.trim().isEmpty ? 'Not configured' : value.trim();
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1020),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stroke),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: posTiny.copyWith(color: muted)),
                const SizedBox(height: 4),
                Text(shown, style: posText.copyWith(color: ink)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Copy',
            onPressed: value.trim().isEmpty ? null : onCopy,
            icon: const Icon(Icons.copy_rounded, color: Color(0xFF38BDF8)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: Text('SezaPay • Zelle', style: posTitle.copyWith(color: orange)),
        actions: [
          IconButton(
            tooltip: 'National payment infrastructure proposal',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SezaPayNationalProposalScreen(),
              ),
            ),
            icon: const Icon(Icons.account_balance_rounded, color: primary),
          ),
          _serviceAiActionButton(
            context,
            serviceKey: 'sezapay',
            resellerId: widget.resellerId,
          ),
          IconButton(
            onPressed: _loading ? null : () => _loadAll(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadAll(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          children: [
            _cardShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Wallet Balance', style: posTiny.copyWith(color: muted)),
                  const SizedBox(height: 8),
                  Text(
                    _fmtUsd(_walletBalanceUsd),
                    style: const TextStyle(
                      color: ink,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _polling
                        ? 'Waiting for Zelle confirmation...'
                        : 'Balance updates after confirmed Zelle deposit only.',
                    style: posSmall.copyWith(
                      color: _polling ? warning : muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _serviceAssistantSection(
              context,
              serviceKey: 'sezapay',
              resellerId: widget.resellerId,
              accentColor: orange,
              backgroundColor: card,
              borderColor: stroke,
              titleColor: ink,
              bodyColor: muted,
            ),
            const SizedBox(height: 14),
            _cardShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Zelle Confirmation (POS)',
                    style: posTitle.copyWith(color: orange),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Reseller POS verifies receiver funding. Give cash to receiver only after confirmation.',
                    style: posSmall.copyWith(color: muted),
                  ),
                  const SizedBox(height: 12),
                  _infoLine(
                    label: 'Business Zelle Email',
                    value: _zelleEmail,
                    onCopy: () async {
                      await Clipboard.setData(ClipboardData(text: _zelleEmail));
                      _toast('Business email copied.');
                    },
                  ),
                  _infoLine(
                    label: 'Business Zelle Phone',
                    value: _zellePhone,
                    onCopy: () async {
                      await Clipboard.setData(ClipboardData(text: _zellePhone));
                      _toast('Business phone copied.');
                    },
                  ),
                  _infoLine(
                    label: 'Your Deposit Code (Memo)',
                    value: _depositCode,
                    onCopy: () async {
                      await Clipboard.setData(ClipboardData(text: _depositCode));
                      _toast('Deposit code copied.');
                    },
                  ),
                  TextField(
                    controller: _expectedAmountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: posText.copyWith(color: ink),
                    decoration: _inputDeco(
                      'Expected amount (USD) - optional',
                    ),
                  ),
                  const SizedBox(height: 12),
                  _orangeButton(
                    onTap: _sendingIntent ? null : _createIntent,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_sendingIntent)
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
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        const SizedBox(width: 10),
                        Text(
                          'Receiver Sent Money',
                          style: posText.copyWith(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _cardShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Instructions', style: posTitle.copyWith(color: primary)),
                  const SizedBox(height: 10),
                  ...(_instructions.isEmpty
                      ? const [
                          Text(
                            'No instructions returned by backend.',
                            style: TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ]
                      : _instructions
                          .map(
                            (line) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                line,
                                style: posSmall.copyWith(color: ink, height: 1.25),
                              ),
                            ),
                          )
                          .toList()),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_statusMessage != null && _statusMessage!.trim().isNotEmpty)
              _cardShell(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _status == 'COMPLETED'
                          ? Icons.check_circle
                          : (_status == 'EXPIRED'
                                ? Icons.warning_amber_rounded
                                : Icons.hourglass_bottom_rounded),
                      color: _status == 'COMPLETED'
                          ? success
                          : (_status == 'EXPIRED' ? warning : primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: posSmall.copyWith(
                          color: _status == 'COMPLETED'
                              ? success
                              : (_status == 'EXPIRED' ? warning : ink),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_statusMessage != null && _statusMessage!.trim().isNotEmpty)
              const SizedBox(height: 14),
            _cardShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cash Payout Details',
                    style: posTitle.copyWith(color: orange),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'When deposit is confirmed, mark the payout after giving cash to receiver.',
                    style: posSmall.copyWith(color: muted),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _receiverNameController,
                    style: posText.copyWith(color: ink),
                    decoration: _inputDeco('Receiver name (optional)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _receiverPhoneController,
                    keyboardType: TextInputType.phone,
                    style: posText.copyWith(color: ink),
                    decoration: _inputDeco('Receiver phone (optional)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _cashPayoutNoteController,
                    style: posText.copyWith(color: ink),
                    decoration: _inputDeco('Payout note (optional)'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _cardShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Receiver Funding / Payout',
                    style: posTitle.copyWith(color: success),
                  ),
                  const SizedBox(height: 10),
                  if (_transactions.isEmpty)
                    Text(
                      'No SezaPay transactions yet.',
                      style: posSmall.copyWith(color: muted),
                    )
                  else
                    ..._transactions.take(12).map((tx) {
                      final txId =
                          (tx['transactionId'] ?? tx['transaction_id'] ?? '')
                              .toString();
                      final type =
                          (tx['type'] ?? '').toString().trim().toLowerCase();
                      final amount = (tx['amountUSD'] as num?)?.toDouble() ??
                          (tx['amount_usd'] as num?)?.toDouble() ??
                          0;
                      final memo =
                          (tx['memoCode'] ?? tx['memo_code'] ?? '').toString();
                      final createdAt =
                          (tx['createdAt'] ?? tx['created_at'] ?? '').toString();
                      final status =
                          (tx['status'] ?? 'completed').toString().toUpperCase();
                      final payoutStatus = _cashPayoutStatusOf(tx);
                      final canPayout = _canCashPayout(tx);
                      final paying = _payingTxIds.contains(txId);
                      final receiverName =
                          (tx['receiverName'] ?? tx['receiver_name'] ?? '')
                              .toString();
                      final receiverPhone =
                          (tx['receiverPhone'] ?? tx['receiver_phone'] ?? '')
                              .toString();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1020),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: stroke),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  _fmtUsd(amount),
                                  style: posText.copyWith(color: success),
                                ),
                                const Spacer(),
                                Text(
                                  type == 'cash_payout_pos' ? 'CASH-OUT' : status,
                                  style: posTiny.copyWith(
                                    color: status == 'COMPLETED'
                                        ? success
                                        : warning,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Memo code: ${memo.isEmpty ? "—" : memo}',
                              style: posTiny.copyWith(color: muted),
                            ),
                            Text(
                              createdAt.isEmpty ? 'Date: —' : 'Date: $createdAt',
                              style: posTiny.copyWith(color: muted),
                            ),
                            Text(
                              'Cash payout: $payoutStatus',
                              style: posTiny.copyWith(
                                color: payoutStatus == 'PAID'
                                    ? success
                                    : (payoutStatus == 'N/A'
                                          ? muted
                                          : warning),
                              ),
                            ),
                            if (receiverName.isNotEmpty || receiverPhone.isNotEmpty)
                              Text(
                                'Receiver: ${receiverName.isEmpty ? "—" : receiverName}${receiverPhone.isEmpty ? "" : " • $receiverPhone"}',
                                style: posTiny.copyWith(color: muted),
                              ),
                            if (canPayout) ...[
                              const SizedBox(height: 10),
                              _orangeButton(
                                onTap: paying
                                    ? null
                                    : () => _markCashPaid(tx),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (paying)
                                      const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    else
                                      const Icon(
                                        Icons.paid_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Cash Paid to Receiver',
                                      style: posSmall.copyWith(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  style: posSmall.copyWith(color: const Color(0xFFFCA5A5)),
                ),
              ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(18),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}
