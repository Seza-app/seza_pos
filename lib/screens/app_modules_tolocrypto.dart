part of 'app_modules.dart';

enum _TolocryptoStep { home, amount, wallet, confirm, processing, success }

class TolocryptoScreen extends StatefulWidget {
  final String vendorId;
  final String agentName;
  final String accessCode;

  const TolocryptoScreen({
    super.key,
    required this.vendorId,
    required this.agentName,
    required this.accessCode,
  });

  @override
  State<TolocryptoScreen> createState() => _TolocryptoScreenState();
}

class _TolocryptoScreenState extends State<TolocryptoScreen> {
  static const String _configuredBase = String.fromEnvironment(
    'TOLOCRYPTO_API_BASE_URL',
    defaultValue: '',
  );

  final _amountController = TextEditingController();
  final _walletController = TextEditingController();
  final _phoneController = TextEditingController();

  _TolocryptoStep _step = _TolocryptoStep.home;
  bool _busy = false;
  String? _error;
  _TolocryptoQuote? _quote;
  _TolocryptoTransaction? _transaction;
  String? _partnerUrl;

  List<String> get _apiBases {
    if (_configuredBase.trim().isNotEmpty) {
      return <String>[_configuredBase.trim()];
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return const <String>['http://127.0.0.1:8790', 'http://10.0.2.2:8790'];
    }
    return const <String>['http://127.0.0.1:8790'];
  }

  @override
  void dispose() {
    _amountController.dispose();
    _walletController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    Object? lastError;
    for (final base in _apiBases) {
      final uri = Uri.parse(base).resolve(path);
      try {
        final response = await http
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 12));
        final decoded = jsonDecode(response.body);
        final data = decoded is Map
            ? decoded.map((key, value) => MapEntry(key.toString(), value))
            : <String, dynamic>{};
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return data;
        }
        throw Exception(
          (data['error'] ?? 'HTTP ${response.statusCode}').toString(),
        );
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Tolocrypto backend unavailable: $lastError');
  }

  Future<void> _loadQuote() async {
    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter a valid cash amount.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await _postJson('/api/tolocrypto/quote', {
        'fiat_amount': amount,
        'fiat_currency': 'USD',
      });
      final quote = _TolocryptoQuote.fromJson(
        (data['quote'] as Map).map(
          (key, value) => MapEntry(key.toString(), value),
        ),
      );
      if (!mounted) return;
      setState(() {
        _quote = quote;
        _step = _TolocryptoStep.wallet;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanWallet() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _TolocryptoQrScannerScreen()),
    );
    if (!mounted || scanned == null) return;
    _walletController.text = scanned.trim();
  }

  bool _walletLooksValid(String value) {
    return RegExp(
      r'^(bc1|[13])[a-zA-HJ-NP-Z0-9]{25,90}$',
    ).hasMatch(value.trim());
  }

  void _review() {
    final wallet = _walletController.text.trim();
    if (!_walletLooksValid(wallet)) {
      setState(() => _error = 'Enter a valid Bitcoin wallet address.');
      return;
    }
    setState(() {
      _error = null;
      _step = _TolocryptoStep.confirm;
    });
  }

  Future<void> _createSession() async {
    final quote = _quote;
    if (quote == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await _postJson('/api/tolocrypto/sessions', {
        'vendor_id': widget.vendorId,
        'customer_phone': _phoneController.text.trim(),
        'crypto_type': 'BTC',
        'fiat_amount': quote.fiatAmount,
        'fiat_currency': quote.fiatCurrency,
        'wallet_address': _walletController.text.trim(),
      });
      final tx = _TolocryptoTransaction.fromJson(
        (data['transaction'] as Map).map(
          (key, value) => MapEntry(key.toString(), value),
        ),
      );
      if (!mounted) return;
      setState(() {
        _transaction = tx;
        _partnerUrl = (data['partnerSessionUrl'] ?? '').toString();
        _step = _TolocryptoStep.processing;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPartnerKyc() async {
    final url = _partnerUrl;
    if (url == null || url.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _TolocryptoPartnerWebView(url: url)),
    );
    if (!mounted) return;
    setState(() => _step = _TolocryptoStep.success);
  }

  Future<void> _printReceipt() async {
    final tx = _transaction;
    if (tx == null) return;
    final receipt = SezaReceipt(
      businessName: 'Tolocrypto',
      accountLabel: 'Buy Bitcoin',
      createdAt: DateTime.now(),
      agentName: widget.agentName,
      resellerId: widget.vendorId,
      accessCode: widget.accessCode,
      msisdn: _phoneController.text.trim().isEmpty
          ? tx.walletAddress
          : _phoneController.text.trim(),
      operatorName: '${tx.partnerName} BTC on-ramp',
      clientAmountHTG: tx.fiatAmount,
      sentAmountHTG: tx.fiatAmount,
      receivedAmountHTG: tx.btcEstimate,
      txnId: tx.id,
      status: tx.status,
    );
    final ok = await SezaThermalPrinter.printReceipt(receipt);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'Receipt printed.' : 'Receipt not printed.')),
    );
  }

  Future<void> _sendReceiptLink(String channel) async {
    final tx = _transaction;
    if (tx == null) return;
    final text = Uri.encodeComponent(
      'Tolocrypto receipt\nTransaction: ${tx.id}\nBTC est: ${tx.btcEstimate}\nWallet: ${tx.walletAddress}\nStatus: ${tx.status}',
    );
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final uri = channel == 'whatsapp'
        ? Uri.parse('https://wa.me/$phone?text=$text')
        : Uri.parse('sms:$phone?body=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Tolocrypto',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _hero(),
            const SizedBox(height: 12),
            if (_error != null) _warning(_error!, danger: true),
            if (_error != null) const SizedBox(height: 10),
            if (_step == _TolocryptoStep.home) _homeStep(),
            if (_step == _TolocryptoStep.amount) _amountStep(),
            if (_step == _TolocryptoStep.wallet) _walletStep(),
            if (_step == _TolocryptoStep.confirm) _confirmStep(),
            if (_step == _TolocryptoStep.processing) _processingStep(),
            if (_step == _TolocryptoStep.success) _successStep(),
          ],
        ),
      ),
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.currency_bitcoin_rounded,
            color: Color(0xFFF59E0B),
            size: 40,
          ),
          SizedBox(height: 10),
          Text(
            'Cash to Bitcoin access point',
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Seza does not custody crypto or run an exchange. Partner handles KYC, AML, payment flow, and crypto delivery.',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _homeStep() {
    return Column(
      children: [
        _bigButton('Buy Bitcoin', Icons.currency_bitcoin_rounded, () {
          setState(() => _step = _TolocryptoStep.amount);
        }),
        const SizedBox(height: 10),
        _bigButton('Help / Create Wallet', Icons.help_outline_rounded, () {
          _showWalletHelp();
        }, secondary: true),
        const SizedBox(height: 10),
        _disabledButton('Sell Bitcoin disabled for V1'),
      ],
    );
  }

  Widget _amountStep() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Buy Bitcoin with Cash'),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Cash amount USD',
              prefixIcon: Icon(Icons.attach_money_rounded),
            ),
          ),
          const SizedBox(height: 12),
          _warning(
            'V1 supports buy Bitcoin only. No sell, cash-out, custody, or user-to-user transfers.',
          ),
          const SizedBox(height: 12),
          _primaryButton(
            _busy ? 'Estimating...' : 'Continue',
            _busy ? null : _loadQuote,
          ),
        ],
      ),
    );
  }

  Widget _walletStep() {
    final quote = _quote!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Wallet Address'),
          _quoteBox(quote),
          const SizedBox(height: 12),
          TextField(
            controller: _walletController,
            decoration: const InputDecoration(
              labelText: 'Bitcoin wallet address',
              prefixIcon: Icon(Icons.account_balance_wallet_rounded),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _outlineButton(
                  'Scan QR',
                  Icons.qr_code_scanner_rounded,
                  _scanWallet,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _outlineButton(
                  'Paste',
                  Icons.content_paste_rounded,
                  () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    _walletController.text = data?.text?.trim() ?? '';
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _warning(
            'Crypto transactions cannot be reversed. Confirm wallet address carefully.',
            danger: true,
          ),
          const SizedBox(height: 12),
          _primaryButton('Review', _review),
        ],
      ),
    );
  }

  Widget _confirmStep() {
    final quote = _quote!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Confirm Purchase'),
          _quoteBox(quote),
          _kv('Wallet', _walletController.text.trim()),
          _kv('Partner', quote.partnerName),
          _kv('Vendor ID', widget.vendorId),
          const SizedBox(height: 10),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Customer phone for receipt',
              prefixIcon: Icon(Icons.phone_rounded),
            ),
          ),
          const SizedBox(height: 12),
          _warning(
            '${quote.partnerName} opens next for KYC/on-ramp. KYC is handled by partner, not Seza.',
          ),
          const SizedBox(height: 12),
          _primaryButton(
            _busy ? 'Creating session...' : 'Open partner KYC',
            _busy ? null : _createSession,
          ),
        ],
      ),
    );
  }

  Widget _processingStep() {
    final tx = _transaction!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Processing'),
          _kv('Transaction ID', tx.id),
          _kv('Status', tx.status),
          _kv('Partner', tx.partnerName),
          const SizedBox(height: 12),
          _primaryButton('Continue in ${tx.partnerName}', _openPartnerKyc),
          const SizedBox(height: 10),
          _outlineButton(
            'Mark as pending receipt',
            Icons.receipt_long_rounded,
            () {
              setState(() => _step = _TolocryptoStep.success);
            },
          ),
        ],
      ),
    );
  }

  Widget _successStep() {
    final tx = _transaction!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Receipt'),
          _kv('Transaction ID', tx.id),
          _kv('BTC estimate', tx.btcEstimate.toStringAsFixed(8)),
          _kv('Wallet', tx.walletAddress),
          _kv('Status', tx.status),
          _kv('Timestamp', tx.updatedAt),
          const SizedBox(height: 12),
          _primaryButton('Print receipt', _printReceipt),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _outlineButton(
                  'SMS',
                  Icons.sms_rounded,
                  () => _sendReceiptLink('sms'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _outlineButton(
                  'WhatsApp',
                  Icons.chat_rounded,
                  () => _sendReceiptLink('whatsapp'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showWalletHelp() {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Wallet help'),
        content: const Text(
          'Customer must provide their own Bitcoin wallet address. Seza should not create custody or hold private keys. Use the partner KYC/on-ramp flow if wallet setup is offered by the partner.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _quoteBox(_TolocryptoQuote quote) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        children: [
          _kv(
            'Cash amount',
            '${quote.fiatAmount.toStringAsFixed(2)} ${quote.fiatCurrency}',
          ),
          _kv('Estimated BTC', quote.btcEstimate.toStringAsFixed(8)),
          _kv(
            'Seza fee',
            '${quote.feeSeza.toStringAsFixed(2)} ${quote.fiatCurrency}',
          ),
          _kv(
            'Partner fee',
            '${quote.feePartner.toStringAsFixed(2)} ${quote.fiatCurrency}',
          ),
          _kv(
            'Total',
            '${quote.total.toStringAsFixed(2)} ${quote.fiatCurrency}',
          ),
        ],
      ),
    );
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF0F172A),
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
      ),
    );
  }

  Widget _warning(String text, {bool danger = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: danger ? const Color(0xFFFEF2F2) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: danger ? const Color(0xFFFCA5A5) : const Color(0xFFBFDBFE),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: danger ? const Color(0xFF991B1B) : const Color(0xFF1D4ED8),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _bigButton(
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool secondary = false,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 72,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 28),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: secondary
              ? const Color(0xFF334155)
              : const Color(0xFFF59E0B),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _disabledButton(String label) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: OutlinedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.lock_rounded),
        label: Text(label),
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback? onTap) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton(onPressed: onTap, child: Text(label)),
    );
  }

  Widget _outlineButton(String label, IconData icon, VoidCallback onTap) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }

  BoxDecoration _card() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE2E8F0)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x120F172A),
          blurRadius: 16,
          offset: Offset(0, 8),
        ),
      ],
    );
  }
}

class _TolocryptoPartnerWebView extends StatefulWidget {
  final String url;

  const _TolocryptoPartnerWebView({required this.url});

  @override
  State<_TolocryptoPartnerWebView> createState() =>
      _TolocryptoPartnerWebViewState();
}

class _TolocryptoPartnerWebViewState extends State<_TolocryptoPartnerWebView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Partner KYC')),
      body: WebViewWidget(controller: _controller),
    );
  }
}

class _TolocryptoQrScannerScreen extends StatefulWidget {
  const _TolocryptoQrScannerScreen();

  @override
  State<_TolocryptoQrScannerScreen> createState() =>
      _TolocryptoQrScannerScreenState();
}

class _TolocryptoQrScannerScreenState
    extends State<_TolocryptoQrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    final value = capture.barcodes.isEmpty
        ? null
        : capture.barcodes.first.rawValue;
    if (value == null || value.trim().isEmpty) return;
    _done = true;
    Navigator.pop(context, value.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan wallet QR')),
      body: MobileScanner(controller: _controller, onDetect: _onDetect),
    );
  }
}

class _TolocryptoQuote {
  final double fiatAmount;
  final String fiatCurrency;
  final double btcEstimate;
  final double feeSeza;
  final double feePartner;
  final double total;
  final String partnerName;

  const _TolocryptoQuote({
    required this.fiatAmount,
    required this.fiatCurrency,
    required this.btcEstimate,
    required this.feeSeza,
    required this.feePartner,
    required this.total,
    required this.partnerName,
  });

  factory _TolocryptoQuote.fromJson(Map<String, dynamic> json) {
    double n(String key) => (json[key] as num?)?.toDouble() ?? 0;
    return _TolocryptoQuote(
      fiatAmount: n('fiatAmount'),
      fiatCurrency: (json['fiatCurrency'] ?? 'USD').toString(),
      btcEstimate: n('btcEstimate'),
      feeSeza: n('feeSeza'),
      feePartner: n('feePartner'),
      total: n('total'),
      partnerName: (json['partnerName'] ?? 'Transak').toString(),
    );
  }
}

class _TolocryptoTransaction {
  final String id;
  final double fiatAmount;
  final String fiatCurrency;
  final double btcEstimate;
  final String walletAddress;
  final String partnerName;
  final String status;
  final String updatedAt;

  const _TolocryptoTransaction({
    required this.id,
    required this.fiatAmount,
    required this.fiatCurrency,
    required this.btcEstimate,
    required this.walletAddress,
    required this.partnerName,
    required this.status,
    required this.updatedAt,
  });

  factory _TolocryptoTransaction.fromJson(Map<String, dynamic> json) {
    double n(String key) => (json[key] as num?)?.toDouble() ?? 0;
    return _TolocryptoTransaction(
      id: (json['id'] ?? '').toString(),
      fiatAmount: n('fiat_amount'),
      fiatCurrency: (json['fiat_currency'] ?? 'USD').toString(),
      btcEstimate: n('btc_estimate'),
      walletAddress: (json['wallet_address'] ?? '').toString(),
      partnerName: (json['partner_name'] ?? 'Transak').toString(),
      status: (json['status'] ?? 'pending').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }
}
