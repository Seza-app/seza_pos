part of 'app_modules.dart';

class MoncashPosScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String sessionToken;

  const MoncashPosScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.sessionToken = '',
  });

  @override
  State<MoncashPosScreen> createState() => _MoncashPosScreenState();
}

class _MoncashPosScreenState extends State<MoncashPosScreen> {
  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFD8E0EE);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color moncashRed = Color(0xFFD8182B);
  static const Color actionBlue = Color(0xFF2563EB);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color dangerRed = Color(0xFFDC2626);

  final String _apiBase = SezaBackendConfig.apiBase;
  final _loginPhoneController = TextEditingController();
  final _loginPinController = TextEditingController();

  bool _showPin = false;
  bool _authLoading = false;
  bool _sessionAuthenticated = false;
  bool _networkOnline = false;
  bool _networkChecking = false;
  bool _dashboardLoading = false;

  bool _merchantConfigured = false;
  double _walletBalanceHTG = 0;
  int _todayTransactions = 0;
  double _todayCommissionHTG = 0;
  DateTime? _lastUpdated;

  @override
  void initState() {
    super.initState();
    _checkNetworkStatus();
  }

  @override
  void dispose() {
    _loginPhoneController.dispose();
    _loginPinController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Reponse JSON invalide.'};
    } catch (_) {
      return {'ok': false, 'error': 'Reponse non-JSON (${resp.statusCode}).'};
    }
  }

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    final list = (raw is List) ? raw : const [];
    return list.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  String _normalizePhone(String raw) {
    var digits = raw.trim().replaceAll(RegExp(r"\D"), '');
    if (digits.length == 8) digits = '509$digits';
    return digits;
  }

  DateTime? _extractTxDate(Map<String, dynamic> row) {
    final ts = row['created_ts'] ?? row['updated_ts'] ?? row['timestamp'];
    if (ts is num) {
      final n = ts.toInt();
      if (n > 0) {
        final ms = n > 1000000000000 ? n : n * 1000;
        return DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
      }
    }

    final txt = (row['created_at'] ?? row['createdAt'] ?? row['date'] ?? '')
        .toString()
        .trim();
    if (txt.isEmpty) return null;
    return DateTime.tryParse(txt)?.toLocal();
  }

  bool _isSuccessStatus(String raw) {
    const ok = <String>{
      'SUCCESS',
      'SUCCESSFUL',
      'SUCCEEDED',
      'COMPLETED',
      'COMPLETE',
      'PAID',
      'CONFIRMED',
      'APPROVED',
    };
    return ok.contains(raw.toUpperCase().trim());
  }

  double _extractCommission(Map<String, dynamic> row) {
    final fromProfit = (row['agent_profit_htg'] as num?)?.toDouble();
    if (fromProfit != null && fromProfit.isFinite && fromProfit > 0) {
      return fromProfit;
    }

    final fromFee = (row['fee_htg'] as num?)?.toDouble();
    if (fromFee != null && fromFee.isFinite && fromFee > 0) {
      return fromFee;
    }

    final amount = (row['amount_htg'] as num?)?.toDouble() ?? 0;
    final net = (row['net_credit_htg'] as num?)?.toDouble() ?? amount;
    final out = amount - net;
    if (out.isFinite && out > 0) return out;
    return 0;
  }

  Future<void> _checkNetworkStatus({bool notify = false}) async {
    if (mounted) setState(() => _networkChecking = true);

    final endpoints = <String>['/api/health', '/api/reseller/ping'];
    var online = false;

    for (final ep in endpoints) {
      try {
        final uri = Uri.parse('$_apiBase$ep');
        final resp = await http.get(uri).timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          online = true;
          break;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _networkOnline = online;
      _networkChecking = false;
    });

    if (notify) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            online
                ? 'Reseau connecte.'
                : 'Hors ligne. Verifiez la connexion terminal.',
          ),
        ),
      );
    }
  }

  Future<void> _loadWalletBalance() async {
    final endpoints = <String>[
      '/api/reseller/dashboard',
      '/api/reseller/overview',
    ];

    for (final ep in endpoints) {
      try {
        final uri = Uri.parse(
          '$_apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=1',
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode != 200 || data['ok'] != true) continue;

        final bal =
            (data['prefundBalanceHTG'] as num?)?.toDouble() ??
            (data['moncashBalanceHTG'] as num?)?.toDouble() ??
            (data['balanceHTG'] as num?)?.toDouble();
        if (!mounted || bal == null || !bal.isFinite) return;
        setState(() => _walletBalanceHTG = bal);
        return;
      } catch (_) {}
    }
  }

  Future<void> _loadMerchantConfig() async {
    final endpoints = <String>[
      '/api/pos/moncash/account-status',
      '/api/reseller/moncash/account-status',
    ];

    try {
      for (final ep in endpoints) {
        final statusUri = Uri.parse(
          '$_apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}',
        );
        final statusResp = await http
            .get(statusUri)
            .timeout(const Duration(seconds: 20));
        final statusData = await _readJson(statusResp);
        if (statusResp.statusCode != 200 || statusData['ok'] != true) continue;
        if (!mounted) return;
        setState(() => _merchantConfigured = statusData['configured'] == true);
        return;
      }
      if (!mounted) return;
      setState(() => _merchantConfigured = false);
    } catch (_) {
      if (mounted) setState(() => _merchantConfigured = false);
    }
  }

  Future<void> _loadDailyMetrics() async {
    try {
      final rechargeUri = Uri.parse(
        '$_apiBase/api/pos/moncash/recharges?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=120',
      );
      final cashoutUri = Uri.parse(
        '$_apiBase/api/pos/moncash/cashouts?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=120',
      );

      final rechargeResp = await http
          .get(rechargeUri)
          .timeout(const Duration(seconds: 20));
      final cashoutResp = await http
          .get(cashoutUri)
          .timeout(const Duration(seconds: 20));
      final rechargeData = await _readJson(rechargeResp);
      final cashoutData = await _readJson(cashoutResp);

      final recharges = _asMapList(rechargeData['recharges']);
      final cashouts = _asMapList(cashoutData['cashouts']);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      var txCount = 0;
      var commission = 0.0;

      for (final row in <Map<String, dynamic>>[...recharges, ...cashouts]) {
        final dt = _extractTxDate(row);
        if (dt == null || dt.isBefore(today)) continue;
        txCount += 1;
        final st = (row['status'] ?? '').toString().toUpperCase().trim();
        if (_isSuccessStatus(st)) {
          commission += _extractCommission(row);
        }
      }

      if (!mounted) return;
      setState(() {
        _todayTransactions = txCount;
        _todayCommissionHTG = commission;
      });
    } catch (_) {
      // Keep previous values if metrics fail.
    }
  }

  Future<void> _refreshDashboard() async {
    if (_dashboardLoading) return;
    if (mounted) setState(() => _dashboardLoading = true);

    await Future.wait<void>([
      _checkNetworkStatus(),
      _loadMerchantConfig(),
      _loadWalletBalance(),
      _loadDailyMetrics(),
    ]);

    if (!mounted) return;
    setState(() {
      _dashboardLoading = false;
      _lastUpdated = DateTime.now();
    });
  }

  Future<void> _authenticateSession() async {
    final phone = _normalizePhone(_loginPhoneController.text);
    final pin = _loginPinController.text.trim();

    if (phone.length != 11 || !phone.startsWith('509')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numero invalide. Utilisez 509XXXXXXXX.')),
      );
      return;
    }
    if (pin.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN invalide (minimum 4 chiffres).')),
      );
      return;
    }

    setState(() => _authLoading = true);
    await _checkNetworkStatus();
    if (!_networkOnline) {
      if (!mounted) return;
      setState(() => _authLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucune connexion reseau disponible.')),
      );
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;

    setState(() {
      _sessionAuthenticated = true;
      _authLoading = false;
    });
    await _refreshDashboard();
  }

  void _logoutMoncashSession() {
    setState(() {
      _sessionAuthenticated = false;
      _loginPinController.clear();
      _showPin = false;
    });
  }

  void _goHomeFromLogin() {
    unawaited(_confirmExitMoncashModule());
  }

  Future<void> _openWhatsAppSupport() async {
    final uri = Uri.parse(
      'https://wa.me/19549018690?text=Bonjour%2C%20j%27ai%20besoin%20d%27aide%20pour%20MonCash%20Agent%20POS%20SezaPay.',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d'ouvrir WhatsApp.")),
      );
    }
  }

  Future<void> _confirmExitMoncashModule() async {
    final inDashboard = _sessionAuthenticated;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: card,
          title: Text(
            inDashboard
                ? 'Quitter MonCash Dashboard ?'
                : 'Quitter MonCash Login ?',
            style: const TextStyle(color: ink),
          ),
          content: const Text(
            'Appuyez sur Reject pour quitter ce module MonCash.',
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
    Navigator.pop(context);
  }

  Future<void> _openDepotPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoncashDepotScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          sessionToken: widget.sessionToken,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshDashboard();
  }

  Future<void> _openProfilePage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoncashProfileScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          walletBalanceHTG: _walletBalanceHTG,
          todayTransactions: _todayTransactions,
          todayCommissionHTG: _todayCommissionHTG,
          lastUpdated: _lastUpdated,
          networkOnline: _networkOnline,
          merchantConfigured: _merchantConfigured,
        ),
      ),
    );
  }

  Future<void> _openRetraitPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoncashRetraitScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          sessionToken: widget.sessionToken,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshDashboard();
  }

  Future<void> _openSendMoneyPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoncashSendMoneyScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshDashboard();
  }

  Future<void> _openMerchantPaymentPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoncashMerchantPaymentScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshDashboard();
  }

  Future<void> _openBalancePage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoncashBalanceScreen(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          initialBalanceHTG: _walletBalanceHTG,
          initialCommissionHTG: _todayCommissionHTG,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshDashboard();
  }

  void _openHistoryPage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoncashHistoryScreen(resellerId: widget.resellerId),
      ),
    );
  }

  void _openMerchantSettingsPage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MoncashMerchantLoginScreen(resellerId: widget.resellerId),
      ),
    );
  }

  Widget _actionTile({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    List<Color> palette(String key) {
      switch (key.trim().toLowerCase()) {
        case 'cash-in':
          return const [Color(0xFF0F766E), Color(0xFF14B8A6)];
        case 'cash-out':
          return const [Color(0xFFB91C1C), Color(0xFFEF4444)];
        case 'send money':
          return const [Color(0xFF6D28D9), Color(0xFF8B5CF6)];
        case 'merchant payment':
          return const [Color(0xFFD97706), Color(0xFFF59E0B)];
        case 'check balance':
          return const [Color(0xFF0E7490), Color(0xFF06B6D4)];
        case 'transaction history':
          return const [Color(0xFFBE123C), Color(0xFFE11D48)];
        default:
          return const [Color(0xFF1D4ED8), Color(0xFF2563EB)];
      }
    }

    final colors = palette(title);
    return Opacity(
      opacity: _dashboardLoading ? 0.75 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _dashboardLoading ? null : onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: Colors.white, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.8,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _todayTransactionsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFE0E7FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.receipt_long_rounded, color: actionBlue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Today Transactions',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  '$_todayTransactions',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 24,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _commissionTodayCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.trending_up_rounded, color: successGreen),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Commission Today',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  'HTG ${_todayCommissionHTG.toStringAsFixed(2)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: successGreen,
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _proLoginFieldDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      filled: true,
      fillColor: const Color(0xFFFFFFFF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      prefixIcon: Icon(icon, color: moncashRed),
      suffixIcon: suffixIcon,
      labelStyle: const TextStyle(
        color: Color(0xFF334155),
        fontWeight: FontWeight.w800,
      ),
      hintStyle: const TextStyle(
        color: Color(0xFF94A3B8),
        fontWeight: FontWeight.w700,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD7E2F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: moncashRed, width: 1.8),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }

  Widget _moncashThemedBackground({required Widget child}) {
    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFFFFF1F3),
                  Color(0xFFF4F6FB),
                  Color(0xFFFDE8EC),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        ),
        Positioned(
          top: -40,
          right: -35,
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: moncashRed.withValues(alpha: 0.08),
            ),
          ),
        ),
        Positioned(
          bottom: -60,
          left: -55,
          child: Container(
            width: 210,
            height: 210,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: moncashRed.withValues(alpha: 0.06),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }

  Widget _loginMetaChip({
    required IconData icon,
    required String label,
    required String value,
    Color tint = moncashRed,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tint.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: tint),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w900,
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

  @override
  Widget build(BuildContext context) {
    if (!_sessionAuthenticated) {
      final canSubmit = !(_authLoading || _networkChecking);
      final networkLabel = _networkChecking
          ? 'Checking...'
          : (_networkOnline ? 'Online' : 'Offline');

      Widget loginButton() {
        return SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: canSubmit ? _authenticateSession : null,
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              shadowColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              disabledForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: canSubmit
                      ? const [Color(0xFFC1121F), Color(0xFFEF4444)]
                      : const [Color(0xFF94A3B8), Color(0xFF94A3B8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _authLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.1,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.lock_open_rounded),
                    const SizedBox(width: 8),
                    const Text(
                      'Login',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          unawaited(_confirmExitMoncashModule());
        },
        child: Scaffold(
          backgroundColor: bg,
          body: _moncashThemedBackground(
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: card.withValues(alpha: 0.98),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: _networkOnline
                                  ? const Color(0xFFFCA5A5)
                                  : stroke,
                              width: _authLoading ? 1.8 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: moncashRed.withValues(
                                  alpha: _authLoading ? 0.18 : 0.08,
                                ),
                                blurRadius: _authLoading ? 34 : 24,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF1F2),
                                      borderRadius: BorderRadius.circular(15),
                                      border: Border.all(
                                        color: moncashRed.withValues(
                                          alpha: 0.2,
                                        ),
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(15),
                                      child: Image.asset(
                                        'assets/moncash.png',
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (
                                              context,
                                              error,
                                              stackTrace,
                                            ) => const Icon(
                                              Icons
                                                  .account_balance_wallet_rounded,
                                              color: moncashRed,
                                              size: 30,
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Moncash Agent Login',
                                          style: TextStyle(
                                            color: ink,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 22,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _networkOnline
                                          ? const Color(0xFF16A34A)
                                          : dangerRed,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _networkOnline
                                              ? Icons.wifi_rounded
                                              : Icons.wifi_off_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          networkLabel,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFB80F21),
                                      Color(0xFFE11D36),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'MonCash DFS Agent POS Terminal',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Easy, convenient, secure mobile money operations.',
                                      style: TextStyle(
                                        color: Color(0xFFFEE2E2),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: const [
                                        _MoncashLoginPill(label: 'Cash-In'),
                                        _MoncashLoginPill(label: 'Cash-Out'),
                                        _MoncashLoginPill(
                                          label: 'Merchant Pay',
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Authenticate your MonCash agent terminal session.',
                                style: TextStyle(
                                  color: muted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  _loginMetaChip(
                                    icon: Icons.verified_user_rounded,
                                    label: 'Security',
                                    value: 'Encrypted',
                                  ),
                                  const SizedBox(width: 8),
                                  _loginMetaChip(
                                    icon: Icons.touch_app_rounded,
                                    label: 'Terminal',
                                    value: 'Touch Optimized',
                                    tint: const Color(0xFFB91C1C),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Credentials',
                                      style: TextStyle(
                                        color: Color(0xFF0F172A),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _loginPhoneController,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.next,
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      decoration: _proLoginFieldDecoration(
                                        label: 'Phone Number',
                                        hint: '509XXXXXXXX',
                                        icon: Icons.phone_iphone_rounded,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: _loginPinController,
                                      keyboardType: TextInputType.number,
                                      obscureText: !_showPin,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) {
                                        if (canSubmit) _authenticateSession();
                                      },
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.1,
                                      ),
                                      decoration: _proLoginFieldDecoration(
                                        label: 'PIN',
                                        hint: '••••',
                                        icon: Icons.lock_outline_rounded,
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(
                                            () => _showPin = !_showPin,
                                          ),
                                          icon: Icon(
                                            _showPin
                                                ? Icons.visibility_off_rounded
                                                : Icons.visibility_rounded,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(child: loginButton()),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: SizedBox(
                                            height: 54,
                                            child: ElevatedButton.icon(
                                              onPressed: canSubmit
                                                  ? _goHomeFromLogin
                                                  : null,
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(
                                                  0xFFB91C1C,
                                                ),
                                                foregroundColor: Colors.white,
                                                elevation: 0,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.home_rounded,
                                              ),
                                              label: const Text(
                                                'Home',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Center(
                                child: TextButton.icon(
                                  onPressed: _openWhatsAppSupport,
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF16A34A),
                                  ),
                                  icon: const Icon(
                                    Icons.chat_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Need help? WhatsApp SezaPay',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFFFF1F2),
                                        Color(0xFFFFE4E6),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: moncashRed.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.handshake_rounded,
                                        size: 14,
                                        color: moncashRed,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'SezaPay • MonCash Haiti Partner',
                                        style: TextStyle(
                                          color: Color(0xFF9F1239),
                                          fontSize: 11,
                                          letterSpacing: 0.1,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_confirmExitMoncashModule());
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          iconTheme: const IconThemeData(color: moncashRed),
          title: const Text(
            'MonCash Agent Dashboard',
            style: TextStyle(color: ink, fontWeight: FontWeight.w900),
          ),
          actions: [
            IconButton(
              onPressed: _openProfilePage,
              icon: const Icon(Icons.account_circle_rounded),
              tooltip: 'Profile',
            ),
            IconButton(
              onPressed: _dashboardLoading ? null : _refreshDashboard,
              icon: _dashboardLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh',
            ),
            IconButton(
              onPressed: _logoutMoncashSession,
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Logout',
            ),
          ],
        ),
        body: _moncashThemedBackground(
          child: LayoutBuilder(
            builder: (context, constraints) {
              const crossAxisCount = 2;
              final twoMetricsPerRow = constraints.maxWidth >= 760;
              final tileAspectRatio = constraints.maxWidth >= 1024
                  ? 2.35
                  : 1.95;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFB80F21), Color(0xFFE11D36)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_user_rounded,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.agentName.trim().isEmpty
                                    ? 'Agent MonCash'
                                    : widget.agentName.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 20,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _networkOnline
                                    ? const Color(0xFF16A34A)
                                    : dangerRed,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _networkOnline ? 'Network OK' : 'Offline',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Agent Wallet Balance',
                          style: TextStyle(
                            color: Color(0xFFFCC6CE),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'HTG ${_walletBalanceHTG.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _lastUpdated == null
                              ? 'Last update: --'
                              : 'Last update: ${_lastUpdated!.toLocal().toString().split('.').first}',
                          style: const TextStyle(
                            color: Color(0xFFFEE2E2),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _serviceAssistantSection(
                    context,
                    serviceKey: 'moncash',
                    resellerId: widget.resellerId,
                    accentColor: moncashRed,
                    backgroundColor: card,
                    borderColor: stroke,
                    titleColor: ink,
                    bodyColor: muted,
                  ),
                  const SizedBox(height: 12),
                  if (twoMetricsPerRow)
                    Row(
                      children: [
                        Expanded(child: _todayTransactionsCard()),
                        const SizedBox(width: 10),
                        Expanded(child: _commissionTodayCard()),
                      ],
                    )
                  else ...[
                    _todayTransactionsCard(),
                    const SizedBox(height: 10),
                    _commissionTodayCard(),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: stroke),
                    ),
                    child: GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: tileAspectRatio,
                      ),
                      children: [
                        _actionTile(
                          title: 'Cash-In',
                          icon: Icons.arrow_downward_rounded,
                          onTap: _openDepotPage,
                        ),
                        _actionTile(
                          title: 'Cash-Out',
                          icon: Icons.arrow_upward_rounded,
                          onTap: _openRetraitPage,
                        ),
                        _actionTile(
                          title: 'Send Money',
                          icon: Icons.send_rounded,
                          onTap: _openSendMoneyPage,
                        ),
                        _actionTile(
                          title: 'Merchant Payment',
                          icon: Icons.qr_code_scanner_rounded,
                          onTap: _openMerchantPaymentPage,
                        ),
                        _actionTile(
                          title: 'Check Balance',
                          icon: Icons.account_balance_wallet_rounded,
                          onTap: _openBalancePage,
                        ),
                        _actionTile(
                          title: 'Transaction History',
                          icon: Icons.history_rounded,
                          onTap: _openHistoryPage,
                        ),
                      ],
                    ),
                  ),
                  if (!_merchantConfigured) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: Color(0xFF92400E),
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Merchant account not connected. Configure Client ID / Secret before live transactions.',
                                  style: TextStyle(
                                    color: Color(0xFF92400E),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _openMerchantSettingsPage,
                              child: const Text(
                                'Setup',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MoncashLoginPill extends StatelessWidget {
  final String label;

  const _MoncashLoginPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    );
  }
}

class MoncashProfileScreen extends StatelessWidget {
  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFD8E0EE);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color moncashRed = Color(0xFFD8182B);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color dangerRed = Color(0xFFDC2626);

  final String resellerId;
  final String agentName;
  final double walletBalanceHTG;
  final int todayTransactions;
  final double todayCommissionHTG;
  final DateTime? lastUpdated;
  final bool networkOnline;
  final bool merchantConfigured;

  const MoncashProfileScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    required this.walletBalanceHTG,
    required this.todayTransactions,
    required this.todayCommissionHTG,
    required this.lastUpdated,
    required this.networkOnline,
    required this.merchantConfigured,
  });

  String _formatDate(DateTime? dt) {
    if (dt == null) return '--';
    return dt.toLocal().toString().split('.').first;
  }

  Widget _chip(String label, bool ok) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFF16A34A) : const Color(0xFFB91C1C),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _metric({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: const TextStyle(color: muted, fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: ink, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayName = agentName.trim().isEmpty
        ? 'Agent MonCash'
        : agentName.trim();
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: moncashRed),
        title: const Text(
          'MonCash Profile',
          style: TextStyle(color: ink, fontWeight: FontWeight.w900),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFB80F21), Color(0xFFE11D36)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/moncash.png',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(
                                Icons.account_circle_rounded,
                                color: Colors.white,
                                size: 34,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                            ),
                          ),
                          Text(
                            'Reseller: $resellerId',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFFCC6CE),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip(
                      networkOnline ? 'Network OK' : 'Network Offline',
                      networkOnline,
                    ),
                    _chip(
                      merchantConfigured
                          ? 'Merchant Connected'
                          : 'Merchant Not Connected',
                      merchantConfigured,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _metric(
            icon: Icons.account_balance_wallet_rounded,
            label: 'Wallet Balance',
            value: 'HTG ${walletBalanceHTG.toStringAsFixed(2)}',
            color: moncashRed,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _metric(
                  icon: Icons.receipt_long_rounded,
                  label: 'Today Transactions',
                  value: '$todayTransactions',
                  color: const Color(0xFF1D4ED8),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metric(
                  icon: Icons.trending_up_rounded,
                  label: 'Today Commission',
                  value: 'HTG ${todayCommissionHTG.toStringAsFixed(2)}',
                  color: successGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MonCash Agent Details',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                _row('Agent Name', displayName),
                _row('Reseller ID', resellerId),
                _row('Last Update', _formatDate(lastUpdated)),
                _row(
                  'Terminal Pattern',
                  'MonCash RED profile with fast-action POS layout',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MoncashSendMoneyScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;

  const MoncashSendMoneyScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
  });

  @override
  State<MoncashSendMoneyScreen> createState() => _MoncashSendMoneyScreenState();
}

class _MoncashSendMoneyScreenState extends State<MoncashSendMoneyScreen> {
  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFD8E0EE);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color actionBlue = Color(0xFF2563EB);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color dangerRed = Color(0xFFDC2626);
  static const Color warningAmber = Color(0xFFD97706);

  final String _apiBase = SezaBackendConfig.apiBase;
  final _phoneController = TextEditingController();
  final _amountController = TextEditingController();

  bool _loading = false;
  String? _status;
  Color _statusColor = muted;

  @override
  void dispose() {
    _phoneController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Reponse JSON invalide.'};
    } catch (_) {
      return {'ok': false, 'error': 'Reponse non-JSON (${resp.statusCode}).'};
    }
  }

  String _normalizePhone(String raw) {
    var digits = raw.trim().replaceAll(RegExp(r'\D'), '');
    if (digits.length == 8) digits = '509$digits';
    return digits;
  }

  String _normalizeStatus(dynamic raw) {
    return (raw ?? '').toString().trim().toUpperCase();
  }

  bool _isSuccessStatus(String status) {
    return const <String>{
      'SUCCESS',
      'SUCCESSFUL',
      'SUCCEEDED',
      'COMPLETED',
      'PAID',
      'CONFIRMED',
    }.contains(status);
  }

  bool _isFailedStatus(String status) {
    return const <String>{
      'FAILED',
      'REJECTED',
      'CANCELLED',
      'CANCELED',
      'ERROR',
      'DECLINED',
    }.contains(status);
  }

  Future<void> _submit() async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );
    final phone = _normalizePhone(_phoneController.text);

    if (amount == null || amount <= 0) {
      setState(() {
        _status = 'Amount invalid.';
        _statusColor = dangerRed;
      });
      return;
    }
    if (phone.length != 11 || !phone.startsWith('509')) {
      setState(() {
        _status = 'Receiver phone invalid. Use 509XXXXXXXX.';
        _statusColor = dangerRed;
      });
      return;
    }

    setState(() {
      _loading = true;
      _status = null;
    });

    final payload = jsonEncode({
      'resellerId': widget.resellerId,
      'agentName': widget.agentName,
      'amountHTG': amount,
      'feeHTG': 0,
      'customerPhone': phone,
      'customerName': '',
      'notes': 'POS send money',
      'mode': 'api',
    });

    final endpoints = <String>[
      '/api/pos/moncash/cashout',
      '/api/reseller/moncash/cashout',
    ];

    try {
      Map<String, dynamic>? data;
      String? lastErr;
      for (final ep in endpoints) {
        final uri = Uri.parse('$_apiBase$ep');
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

      if (!mounted) return;
      if (data == null) {
        setState(() {
          _status = lastErr ?? 'Send money failed.';
          _statusColor = dangerRed;
        });
        return;
      }

      final cashout = (data['cashout'] is Map)
          ? (data['cashout'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};
      final ref = (cashout['reference'] ?? '').toString().trim();
      final status = _normalizeStatus(data['status'] ?? cashout['status']);

      if (_isSuccessStatus(status)) {
        setState(() {
          _status = 'Transfer successful${ref.isEmpty ? '' : ' • Ref: $ref'}';
          _statusColor = successGreen;
          _amountController.clear();
          _phoneController.clear();
        });
      } else if (_isFailedStatus(status)) {
        setState(() {
          _status = 'Transfer failed${ref.isEmpty ? '' : ' • Ref: $ref'}';
          _statusColor = dangerRed;
        });
      } else {
        setState(() {
          _status =
              'Transfer submitted${ref.isEmpty ? '' : ' • Ref: $ref'} • Status: ${status.isEmpty ? 'PENDING' : status}';
          _statusColor = warningAmber;
        });
      }
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _status = 'Timeout transfer. Retry.';
        _statusColor = dangerRed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = 'Network error.';
        _statusColor = dangerRed;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFFD8182B)),
        title: const Text(
          'Send Money',
          style: TextStyle(color: ink, fontWeight: FontWeight.w900),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Transfer funds between wallets',
                  style: TextStyle(color: muted, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(color: Colors.black),
                  decoration: InputDecoration(
                    labelText: 'Receiver phone number',
                    hintText: '509XXXXXXXX',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    labelStyle: const TextStyle(
                      color: Color(0xFF334155),
                      fontWeight: FontWeight.w800,
                    ),
                    hintStyle: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontWeight: FontWeight.w700,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFD7E2F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: Color(0xFF2563EB),
                        width: 1.7,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(color: Colors.black),
                  decoration: InputDecoration(
                    labelText: 'Amount (HTG)',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    labelStyle: const TextStyle(
                      color: Color(0xFF334155),
                      fontWeight: FontWeight.w800,
                    ),
                    hintStyle: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontWeight: FontWeight.w700,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFD7E2F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: Color(0xFF2563EB),
                        width: 1.7,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: actionBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.1,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Send',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: _loading
                            ? null
                            : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_status != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _status!,
                    style: TextStyle(
                      color: _statusColor,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MoncashMerchantPaymentScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;

  const MoncashMerchantPaymentScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
  });

  @override
  State<MoncashMerchantPaymentScreen> createState() =>
      _MoncashMerchantPaymentScreenState();
}

class _MoncashMerchantPaymentScreenState
    extends State<MoncashMerchantPaymentScreen> {
  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFD8E0EE);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color actionBlue = Color(0xFF2563EB);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color dangerRed = Color(0xFFDC2626);
  static const Color warningAmber = Color(0xFFD97706);

  final String _apiBase = SezaBackendConfig.apiBase;
  final _amountController = TextEditingController();

  bool _loadingPay = false;
  bool _loadingVerify = false;
  bool _rejectingPayment = false;
  String? _status;
  Color _statusColor = muted;
  String? _reference;
  String? _qrPayload;
  String? _paymentIdempotencyKey;
  String? _journalTransactionId;
  int? _journalAmountMinor;
  bool _journalCreated = false;
  bool _journalSubmitted = false;
  bool _journalApproved = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Reponse JSON invalide.'};
    } catch (_) {
      return {'ok': false, 'error': 'Reponse non-JSON (${resp.statusCode}).'};
    }
  }

  String _normalizeStatus(dynamic raw) {
    return (raw ?? '').toString().trim().toUpperCase();
  }

  bool _isSuccessStatus(String status) {
    return const <String>{
      'SUCCESS',
      'SUCCESSFUL',
      'SUCCEEDED',
      'COMPLETED',
      'PAID',
      'CONFIRMED',
      'APPROVED',
    }.contains(status);
  }

  bool _isFailedStatus(String status) {
    return const <String>{
      'FAILED',
      'REJECTED',
      'CANCELLED',
      'CANCELED',
      'ERROR',
      'DECLINED',
      'VOID',
      'EXPIRED',
    }.contains(status);
  }

  Future<void> _generateQr() => _requestPayment();

  Future<void> _requestPayment() async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );
    if (amount == null || amount <= 0) {
      setState(() {
        _status = 'Amount invalid.';
        _statusColor = dangerRed;
      });
      return;
    }

    setState(() {
      _loadingPay = true;
      _status = null;
    });

    _paymentIdempotencyKey ??= SezaApiClient.newIdempotencyKey();
    final amountMinor = (amount * 100).round();
    _journalTransactionId ??= _paymentIdempotencyKey;
    _journalAmountMinor ??= amountMinor;
    final payload = jsonEncode({
      'amountHTG': amount,
      'moncashPhone': '',
      'agentName': widget.agentName,
      'resellerId': widget.resellerId,
      'saleType': 'merchant_payment',
      'idempotencyKey': _paymentIdempotencyKey,
    });

    final endpoints = <String>[
      '/api/reseller/wallet/moncash-request',
      '/api/pos/wallet/moncash-request',
      '/api/pos/moncash/request',
      '/api/moncash-request',
    ];

    try {
      if (!_journalCreated) {
        await SezaOsRuntime.instance.recordCreated(
          transactionId: _journalTransactionId!,
          idempotencyKey: _paymentIdempotencyKey!,
          amountMinor: amountMinor,
          rail: 'moncash',
        );
        _journalCreated = true;
      }
      Map<String, dynamic>? data;
      String? lastErr;
      for (final ep in endpoints) {
        final uri = Uri.parse('$_apiBase$ep');
        final resp = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Idempotency-Key': _paymentIdempotencyKey!,
              },
              body: payload,
            )
            .timeout(const Duration(seconds: 25));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 &&
            decoded['ok'] == true &&
            decoded['redirectUrl'] != null) {
          data = decoded;
          break;
        }
        lastErr = (decoded['error'] ?? 'HTTP ${resp.statusCode} sur $ep')
            .toString();
      }

      if (!mounted) return;
      if (data == null) {
        setState(() {
          _status = lastErr ?? 'Payment request failed.';
          _statusColor = dangerRed;
        });
        return;
      }

      final ref =
          (data['reference'] ?? data['orderId'] ?? data['order_id'] ?? '')
              .toString()
              .trim();
      final redirectUrl = (data['redirectUrl'] ?? '').toString().trim();
      final uri = Uri.tryParse(redirectUrl);
      if (uri == null || ref.isEmpty) {
        setState(() {
          _status = 'MonCash response is missing a checkout URL or order ref.';
          _statusColor = dangerRed;
        });
        return;
      }
      if (!_journalSubmitted) {
        await SezaOsRuntime.instance.recordSubmitted(
          transactionId: _journalTransactionId!,
          idempotencyKey: _paymentIdempotencyKey!,
          amountMinor: _journalAmountMinor!,
          rail: 'moncash',
          providerReference: ref,
        );
        _journalSubmitted = true;
      }

      setState(() {
        _reference = ref;
        _qrPayload = uri.toString();
        _status = 'Dynamic MonCash QR ready. Ref: $ref';
        _statusColor = actionBlue;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _status = 'Timeout request.';
        _statusColor = dangerRed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = 'Network error.';
        _statusColor = dangerRed;
      });
    } finally {
      if (mounted) setState(() => _loadingPay = false);
    }
  }

  Future<void> _verifyPaymentStatus() async {
    final ref = (_reference ?? '').trim();
    if (ref.isEmpty) {
      setState(() {
        _status = 'No reference to verify.';
        _statusColor = dangerRed;
      });
      return;
    }

    setState(() => _loadingVerify = true);
    final endpoints = <String>[
      '/api/pos/moncash/status/${Uri.encodeComponent(ref)}',
      '/api/reseller/moncash/status/${Uri.encodeComponent(ref)}',
    ];

    try {
      Map<String, dynamic>? data;
      String? lastErr;
      for (final ep in endpoints) {
        final uri = Uri.parse(
          '$_apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&verify=1',
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded['ok'] == true) {
          data = decoded;
          break;
        }
        lastErr = (decoded['error'] ?? 'HTTP ${resp.statusCode} sur $ep')
            .toString();
      }

      if (!mounted) return;
      if (data == null) {
        setState(() {
          _status = lastErr ?? 'Unable to verify payment.';
          _statusColor = dangerRed;
        });
        return;
      }

      final recharge = (data['recharge'] is Map)
          ? (data['recharge'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};
      final st = _normalizeStatus(
        recharge['status'] ??
            data['status'] ??
            data['paymentStatus'] ??
            data['payment_status'] ??
            data['verifyState'],
      );

      if (_isSuccessStatus(st)) {
        if (!_journalApproved) {
          try {
            await SezaOsRuntime.instance.recordApproved(
              transactionId: _journalTransactionId!,
              idempotencyKey: _paymentIdempotencyKey!,
              amountMinor: _journalAmountMinor!,
              rail: 'moncash',
              providerReference: ref,
            );
            _journalApproved = true;
          } on ReadinessBlockedException {
            if (!mounted) return;
            setState(() {
              _status =
                  'MonCash confirmed payment, but local approval is blocked. '
                  'Contact support.';
              _statusColor = dangerRed;
            });
            return;
          }
        }
        setState(() {
          _status = 'Payment successful.';
          _statusColor = successGreen;
          _qrPayload = null;
          _paymentIdempotencyKey = null;
          _journalTransactionId = null;
          _journalAmountMinor = null;
          _journalCreated = false;
          _journalSubmitted = false;
          _journalApproved = false;
        });
      } else if (_isFailedStatus(st)) {
        if (_journalTransactionId != null &&
            _paymentIdempotencyKey != null &&
            _journalAmountMinor != null) {
          try {
            await SezaOsRuntime.instance.recordTerminalOutcome(
              transactionId: _journalTransactionId!,
              idempotencyKey: _paymentIdempotencyKey!,
              amountMinor: _journalAmountMinor!,
              rail: 'moncash',
              providerReference: ref,
              cancelled: st == 'CANCELLED' || st == 'CANCELED',
            );
          } catch (_) {
            // Keep the unresolved journal entry for support reconciliation.
          }
        }
        setState(() {
          _status = 'Payment failed ($st).';
          _statusColor = dangerRed;
          _qrPayload = null;
          _paymentIdempotencyKey = null;
          _journalTransactionId = null;
          _journalAmountMinor = null;
          _journalCreated = false;
          _journalSubmitted = false;
          _journalApproved = false;
        });
      } else {
        setState(() {
          _status = 'Payment pending (${st.isEmpty ? 'PENDING' : st}).';
          _statusColor = warningAmber;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = 'Network error while verifying.';
        _statusColor = dangerRed;
      });
    } finally {
      if (mounted) setState(() => _loadingVerify = false);
    }
  }

  Future<void> _openMerchantCheckoutOnDevice() async {
    final uri = Uri.tryParse(_qrPayload ?? '');
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!mounted || opened) return;
    setState(() {
      _status = 'Unable to open MonCash on this device.';
      _statusColor = dangerRed;
    });
  }

  Future<void> _rejectPaymentReference() async {
    final ref = (_reference ?? '').trim();
    if (ref.isEmpty) return;
    if (mounted) setState(() => _rejectingPayment = true);
    try {
      final uri = Uri.parse(
        '$_apiBase/api/moncash/cancel?ref=${Uri.encodeQueryComponent(ref)}&resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&raw=1',
      );
      await http.get(uri).timeout(const Duration(seconds: 12));
    } catch (_) {
      // Keep local reject state even if endpoint is unreachable.
    } finally {
      if (_journalTransactionId != null &&
          _paymentIdempotencyKey != null &&
          _journalAmountMinor != null) {
        try {
          await SezaOsRuntime.instance.recordTerminalOutcome(
            transactionId: _journalTransactionId!,
            idempotencyKey: _paymentIdempotencyKey!,
            amountMinor: _journalAmountMinor!,
            rail: 'moncash',
            providerReference: ref,
            cancelled: true,
          );
        } catch (_) {
          // Keep the unresolved journal entry for support reconciliation.
        }
      }
      if (mounted) {
        setState(() {
          _reference = null;
          _qrPayload = null;
          _status = 'Payment rejected.';
          _statusColor = dangerRed;
          _rejectingPayment = false;
          _paymentIdempotencyKey = null;
          _journalTransactionId = null;
          _journalAmountMinor = null;
          _journalCreated = false;
          _journalSubmitted = false;
          _journalApproved = false;
        });
      }
    }
  }

  Future<void> _confirmRejectAndExit() async {
    final hasPendingReference = (_reference ?? '').trim().isNotEmpty;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: card,
          title: const Text(
            'Quitter Merchant Payment ?',
            style: TextStyle(color: ink),
          ),
          content: Text(
            hasPendingReference
                ? 'Appuyez sur Reject pour rejeter ce paiement et revenir au module MonCash.'
                : 'Appuyez sur Reject pour revenir au module MonCash.',
            style: const TextStyle(color: muted),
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
    if (hasPendingReference) {
      await _rejectPaymentReference();
      if (!mounted) return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_confirmRejectAndExit());
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          iconTheme: const IconThemeData(color: Color(0xFFD8182B)),
          title: const Text(
            'Merchant Payment',
            style: TextStyle(color: ink, fontWeight: FontWeight.w900),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: stroke),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Customer pays merchant with MonCash.',
                    style: TextStyle(color: muted, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      labelText: 'Amount (HTG)',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      labelStyle: const TextStyle(
                        color: Color(0xFF334155),
                        fontWeight: FontWeight.w800,
                      ),
                      hintStyle: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w700,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD7E2F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: Color(0xFF2563EB),
                          width: 1.7,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _loadingPay ? null : _generateQr,
                        icon: const Icon(Icons.qr_code_rounded),
                        label: const Text(
                          'Generate dynamic QR',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      if ((_reference ?? '').isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: (_loadingVerify || _rejectingPayment)
                              ? null
                              : _verifyPaymentStatus,
                          icon: _loadingVerify
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.verified_rounded),
                          label: const Text(
                            'Verify',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      if ((_reference ?? '').isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: (_loadingVerify || _rejectingPayment)
                              ? null
                              : _rejectPaymentReference,
                          icon: _rejectingPayment
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.cancel_rounded,
                                  color: dangerRed,
                                ),
                          label: const Text(
                            'Reject',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: dangerRed,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_qrPayload != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: stroke),
                      ),
                      child: Column(
                        children: [
                          QrImageView(
                            data: _qrPayload!,
                            size: 180,
                            backgroundColor: Colors.white,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Show this QR to customer',
                            style: TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _openMerchantCheckoutOnDevice,
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Open on this device'),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Receipt is available only after MonCash confirms '
                            'the payment.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_status != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _status!,
                      style: TextStyle(
                        color: _statusColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MoncashBalanceScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final double? initialBalanceHTG;
  final double? initialCommissionHTG;

  const MoncashBalanceScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.initialBalanceHTG,
    this.initialCommissionHTG,
  });

  @override
  State<MoncashBalanceScreen> createState() => _MoncashBalanceScreenState();
}

class _MoncashBalanceScreenState extends State<MoncashBalanceScreen> {
  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFD8E0EE);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color successGreen = Color(0xFF16A34A);

  final String _apiBase = SezaBackendConfig.apiBase;
  double _balanceHTG = 0;
  double _commissionHTG = 0;
  DateTime? _lastUpdate;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _balanceHTG = widget.initialBalanceHTG ?? 0;
    _commissionHTG = widget.initialCommissionHTG ?? 0;
    _load();
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Reponse JSON invalide.'};
    } catch (_) {
      return {'ok': false, 'error': 'Reponse non-JSON (${resp.statusCode}).'};
    }
  }

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    final list = (raw is List) ? raw : const [];
    return list.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  DateTime? _extractTxDate(Map<String, dynamic> row) {
    final ts = row['created_ts'] ?? row['updated_ts'] ?? row['timestamp'];
    if (ts is num) {
      final n = ts.toInt();
      if (n > 0) {
        final ms = n > 1000000000000 ? n : n * 1000;
        return DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
      }
    }
    final txt = (row['created_at'] ?? row['createdAt'] ?? '').toString().trim();
    if (txt.isEmpty) return null;
    return DateTime.tryParse(txt)?.toLocal();
  }

  bool _isSuccessStatus(String raw) {
    return const <String>{
      'SUCCESS',
      'SUCCESSFUL',
      'SUCCEEDED',
      'COMPLETED',
      'PAID',
      'CONFIRMED',
      'APPROVED',
    }.contains(raw.toUpperCase().trim());
  }

  double _extractCommission(Map<String, dynamic> row) {
    final fromProfit = (row['agent_profit_htg'] as num?)?.toDouble();
    if (fromProfit != null && fromProfit.isFinite && fromProfit > 0) {
      return fromProfit;
    }

    final fromFee = (row['fee_htg'] as num?)?.toDouble();
    if (fromFee != null && fromFee.isFinite && fromFee > 0) {
      return fromFee;
    }

    final amount = (row['amount_htg'] as num?)?.toDouble() ?? 0;
    final net = (row['net_credit_htg'] as num?)?.toDouble() ?? amount;
    final out = amount - net;
    if (out.isFinite && out > 0) return out;
    return 0;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final balUri = Uri.parse(
        '$_apiBase/api/reseller/dashboard?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=1',
      );
      final rBal = await http.get(balUri).timeout(const Duration(seconds: 20));
      final dBal = await _readJson(rBal);
      final balance =
          (dBal['prefundBalanceHTG'] as num?)?.toDouble() ??
          (dBal['moncashBalanceHTG'] as num?)?.toDouble() ??
          (dBal['balanceHTG'] as num?)?.toDouble() ??
          _balanceHTG;

      final rechargeUri = Uri.parse(
        '$_apiBase/api/pos/moncash/recharges?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=120',
      );
      final cashoutUri = Uri.parse(
        '$_apiBase/api/pos/moncash/cashouts?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=120',
      );
      final r1 = await http
          .get(rechargeUri)
          .timeout(const Duration(seconds: 20));
      final r2 = await http
          .get(cashoutUri)
          .timeout(const Duration(seconds: 20));
      final d1 = await _readJson(r1);
      final d2 = await _readJson(r2);
      final all = <Map<String, dynamic>>[
        ..._asMapList(d1['recharges']),
        ..._asMapList(d2['cashouts']),
      ];

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      var comm = 0.0;
      for (final row in all) {
        final dt = _extractTxDate(row);
        if (dt == null || dt.isBefore(today)) continue;
        final st = (row['status'] ?? '').toString().toUpperCase().trim();
        if (_isSuccessStatus(st)) {
          comm += _extractCommission(row);
        }
      }

      if (!mounted) return;
      setState(() {
        _balanceHTG = balance;
        _commissionHTG = comm;
        _lastUpdate = DateTime.now();
      });
    } catch (_) {
      // Keep previous values.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFFD8182B)),
        title: const Text(
          'Balance',
          style: TextStyle(color: ink, fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Available Balance',
                  style: TextStyle(color: muted, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'HTG ${_balanceHTG.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 36,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Commission Balance (Today)',
                  style: TextStyle(color: muted, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'HTG ${_commissionHTG.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: successGreen,
                    fontWeight: FontWeight.w900,
                    fontSize: 32,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stroke),
            ),
            child: Text(
              _lastUpdate == null
                  ? 'Last update: --'
                  : 'Last update: ${_lastUpdate!.toLocal().toString().split('.').first}',
              style: const TextStyle(color: muted, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class MoncashDepotScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String sessionToken;

  const MoncashDepotScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.sessionToken = '',
  });

  @override
  State<MoncashDepotScreen> createState() => _MoncashDepotScreenState();
}

class _MoncashDepotScreenState extends State<MoncashDepotScreen> {
  static const Color bg = Color(0xFFF8F5EF);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFE8E1D5);
  static const Color ink = Color(0xFF1F2937);
  static const Color muted = Color(0xFF6B7280);
  static const Color muted2 = Color(0xFF9CA3AF);
  static const Color moncashOrange = Color(0xFFD8182B);
  static const Color orange2 = Color(0xFFEF4444);

  final String apiBase = SezaBackendConfig.apiBase;

  late final SezaApiClient _api = SezaApiClient(
    baseUrl: apiBase,
    sessionToken: widget.sessionToken,
    resellerId: widget.resellerId,
    defaultTimeout: const Duration(seconds: 25),
  );
  String? _paymentIdempotencyKey;
  String? _journalTransactionId;
  int? _journalAmountMinor;
  String? _checkoutUrl;
  bool _journalCreated = false;
  bool _journalSubmitted = false;
  bool _journalApproved = false;

  final _amountController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _loadingQuote = false;
  bool _loadingPay = false;
  bool _loadingStatus = false;
  bool _rejectingStatus = false;
  bool _loadingMerchant = false;
  bool _merchantConfigured = false;
  String _merchantSource = "unknown";

  String? _reference;
  String? _status;
  bool _statusOk = false;
  double? _feeHTG;
  double? _netHTG;
  double? _feePercent;
  double? _minFeeHTG;
  Timer? _statusTimer;
  int _statusChecks = 0;

  @override
  void initState() {
    super.initState();
    _loadMerchantStatus();
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _amountController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  InputDecoration _inputDeco(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted2, fontWeight: FontWeight.w800),
      filled: true,
      fillColor: const Color(0xFFF8F5EF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: moncashOrange, width: 1.6),
      ),
    );
  }

  Widget _orangeButton({required VoidCallback? onTap, required Widget child}) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(colors: [moncashOrange, orange2]),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {"ok": false, "error": "Réponse JSON invalide."};
    } catch (_) {
      return {"ok": false, "error": "Réponse non-JSON (${resp.statusCode})."};
    }
  }

  double? _amountValue() {
    final v = _amountController.text.trim().replaceAll(",", ".");
    return double.tryParse(v);
  }

  String _normalizePhone() {
    String phone = _phoneController.text.trim().replaceAll(RegExp(r"\D"), "");
    if (phone.isEmpty) return "";
    if (phone.length == 8) phone = "509$phone";
    return phone;
  }

  String _normalizeRechargeStatus(dynamic raw) {
    return (raw ?? "").toString().trim().toUpperCase();
  }

  String _humanizeMoncashError(String raw) {
    final msg = raw.trim();
    final low = msg.toLowerCase();
    if (low.contains("oauth/token") &&
        (low.contains("401") || low.contains("unauthorized"))) {
      return "MonCash refuse le compte marchand (401). Reconnectez Client ID / Client Secret.";
    }
    if (low.contains("unauthorized")) {
      return "MonCash a rejeté la demande (Unauthorized). Vérifiez le compte marchand MonCash.";
    }
    return msg;
  }

  bool _isConfirmedStatus(String status) {
    const ok = <String>{
      "CONFIRMED",
      "PAID",
      "SUCCESS",
      "SUCCESSFUL",
      "SUCCEEDED",
      "COMPLETED",
      "COMPLETE",
      "APPROVED",
    };
    return ok.contains(status);
  }

  bool _isFailedStatus(String status) {
    const ko = <String>{
      "REJECTED",
      "CANCELLED",
      "CANCELED",
      "FAILED",
      "FAILURE",
      "DECLINED",
      "ERROR",
      "VOID",
      "EXPIRED",
    };
    return ko.contains(status);
  }

  void _startStatusPolling(String reference) {
    _reference = reference;
    _statusChecks = 0;
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      _statusChecks += 1;
      if (_statusChecks > 20) {
        timer.cancel();
        return;
      }
      _refreshStatus(silent: true);
    });
  }

  void _stopStatusPolling() {
    _statusTimer?.cancel();
    _statusTimer = null;
  }

  Future<void> _loadMerchantStatus() async {
    setState(() => _loadingMerchant = true);
    try {
      final endpoints = <String>[
        "/api/pos/moncash/account-status",
        "/api/reseller/moncash/account-status",
      ];
      var loaded = false;
      for (final ep in endpoints) {
        final uri = Uri.parse(
          "$apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}",
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode == 200 && data["ok"] == true) {
          loaded = true;
          if (!mounted) return;
          setState(() {
            _merchantConfigured = data["configured"] == true;
            _merchantSource = (data["source"] ?? "unknown").toString();
          });
          break;
        }
      }
      if (!loaded && mounted) {
        setState(() {
          _merchantConfigured = false;
          _merchantSource = "unknown";
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _merchantConfigured = false;
        _merchantSource = "unknown";
      });
    } finally {
      if (mounted) setState(() => _loadingMerchant = false);
    }
  }

  Future<void> _loadQuote() async {
    final amount = _amountValue();
    if (amount == null || amount <= 0) {
      setState(() {
        _status = "Montant MonCash invalide.";
        _statusOk = false;
      });
      return;
    }

    setState(() {
      _loadingQuote = true;
      _status = null;
    });
    try {
      final payload = jsonEncode({"amountHTG": amount});
      final endpoints = <String>[
        "/api/pos/moncash/quote",
        "/api/reseller/moncash/quote",
      ];
      Map<String, dynamic>? data;
      String? lastErr;
      for (final ep in endpoints) {
        final uri = Uri.parse("$apiBase$ep");
        final resp = await http
            .post(
              uri,
              headers: {"Content-Type": "application/json"},
              body: payload,
            )
            .timeout(const Duration(seconds: 20));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded["ok"] == true) {
          data = decoded;
          break;
        }
        lastErr = _humanizeMoncashError(
          (decoded["error"] ?? "HTTP ${resp.statusCode} sur $ep").toString(),
        );
      }
      if (!mounted) return;
      if (data == null) {
        setState(() {
          _status = lastErr ?? "Erreur calcul frais MonCash.";
          _statusOk = false;
        });
        return;
      }
      final quoteData = data;
      setState(() {
        _feeHTG = (quoteData["feeHTG"] as num?)?.toDouble();
        _netHTG = (quoteData["netCreditHTG"] as num?)?.toDouble();
        _feePercent = (quoteData["feePercent"] as num?)?.toDouble();
        _minFeeHTG = (quoteData["minFeeHTG"] as num?)?.toDouble();
        _status = "Tarification MonCash calculée.";
        _statusOk = true;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _status = "Timeout calcul frais MonCash.";
        _statusOk = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = "Erreur réseau calcul frais MonCash.";
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _loadingQuote = false);
    }
  }

  Future<void> _startPayment() async {
    final amount = _amountValue();
    if (amount == null || amount <= 0) {
      setState(() {
        _status = "Montant MonCash invalide.";
        _statusOk = false;
      });
      return;
    }
    final phone = _normalizePhone();
    if (phone.isNotEmpty && (phone.length != 11 || !phone.startsWith("509"))) {
      setState(() {
        _status = "Numéro MonCash invalide. Utilisez 509XXXXXXXX.";
        _statusOk = false;
      });
      return;
    }
    if (!_merchantConfigured) {
      setState(() {
        _status =
            "Compte marchand non connecté. Connectez-le dans le module MonCash.";
        _statusOk = false;
      });
      return;
    }
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;

    setState(() {
      _loadingPay = true;
      _status = null;
    });
    try {
      _paymentIdempotencyKey ??= SezaApiClient.newIdempotencyKey();
      final amountMinor = (amount * 100).round();
      _journalTransactionId ??= _paymentIdempotencyKey;
      _journalAmountMinor ??= amountMinor;
      if (!_journalCreated) {
        await SezaOsRuntime.instance.recordCreated(
          transactionId: _journalTransactionId!,
          idempotencyKey: _paymentIdempotencyKey!,
          amountMinor: amountMinor,
          rail: 'moncash',
        );
        _journalCreated = true;
      }
      final payload = <String, dynamic>{
        "amountHTG": amount,
        "moncashPhone": phone,
        "agentName": widget.agentName,
        "resellerId": widget.resellerId,
        "idempotencyKey": _paymentIdempotencyKey,
      };
      final endpoints = <String>[
        "/api/reseller/wallet/moncash-request",
        "/api/pos/wallet/moncash-request",
        "/api/pos/moncash/request",
        "/api/moncash-request",
      ];
      Map<String, dynamic>? data;
      String? lastErr;
      try {
        final result = await _api.postOnce(
          endpoints: endpoints,
          body: payload,
          idempotencyKey: _paymentIdempotencyKey!,
        );
        if (result.body["redirectUrl"] != null) {
          data = result.body;
        } else {
          lastErr = "Réponse MonCash sans redirectUrl.";
        }
      } on SezaApiException catch (e) {
        lastErr = _humanizeMoncashError(e.message);
      }
      if (!mounted) return;
      if (data == null) {
        setState(() {
          _status = lastErr ?? "Échec création paiement MonCash.";
          _statusOk = false;
        });
        return;
      }

      _feeHTG = (data["feeHTG"] as num?)?.toDouble() ?? _feeHTG;
      _netHTG = (data["netCreditHTG"] as num?)?.toDouble() ?? _netHTG;
      _feePercent = (data["feePercent"] as num?)?.toDouble() ?? _feePercent;
      _minFeeHTG = (data["minFeeHTG"] as num?)?.toDouble() ?? _minFeeHTG;
      _reference =
          (data["reference"] ?? data["orderId"] ?? data["order_id"] ?? "")
              .toString()
              .trim();
      if ((_reference ?? "").isEmpty) {
        setState(() {
          _status = "Réponse MonCash sans référence de commande.";
          _statusOk = false;
        });
        return;
      }
      if (!_journalSubmitted) {
        await SezaOsRuntime.instance.recordSubmitted(
          transactionId: _journalTransactionId!,
          idempotencyKey: _paymentIdempotencyKey!,
          amountMinor: _journalAmountMinor!,
          rail: 'moncash',
          providerReference: _reference!,
        );
        _journalSubmitted = true;
      }
      _startStatusPolling(_reference!);

      final link = Uri.tryParse(data["redirectUrl"].toString());
      if (link == null) {
        setState(() {
          _status = "redirectUrl MonCash invalide.";
          _statusOk = false;
        });
        return;
      }

      setState(() {
        _checkoutUrl = link.toString();
        _status = _reference == null || _reference!.isEmpty
            ? "Scannez le QR pour autoriser dans MonCash."
            : "QR MonCash prêt. Réf: $_reference";
        _statusOk = true;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _status = "Timeout MonCash. Réessayez.";
        _statusOk = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = "Erreur réseau MonCash.";
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _loadingPay = false);
    }
  }

  Future<void> _refreshStatus({bool silent = false}) async {
    final ref = (_reference ?? "").trim();
    if (ref.isEmpty) {
      if (!silent) {
        setState(() {
          _status = "Aucune référence à vérifier.";
          _statusOk = false;
        });
      }
      return;
    }
    setState(() => _loadingStatus = true);
    try {
      final endpoints = <String>[
        "/api/pos/moncash/status/${Uri.encodeComponent(ref)}",
        "/api/reseller/moncash/status/${Uri.encodeComponent(ref)}",
      ];
      Map<String, dynamic>? data;
      String? lastErr;
      for (final ep in endpoints) {
        final uri = Uri.parse(
          "$apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&verify=1",
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded["ok"] == true) {
          data = decoded;
          break;
        }
        lastErr = _humanizeMoncashError(
          (decoded["error"] ?? "HTTP ${resp.statusCode} sur $ep").toString(),
        );
      }
      if (!mounted) return;
      if (data == null) {
        if (!silent) {
          setState(() {
            _status = lastErr ?? "Erreur vérification MonCash.";
            _statusOk = false;
          });
        }
        return;
      }
      final recharge = (data["recharge"] is Map)
          ? (data["recharge"] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};
      final st = _normalizeRechargeStatus(
        recharge["status"] ??
            data["status"] ??
            data["paymentStatus"] ??
            data["payment_status"] ??
            data["verifyState"],
      );
      if (_isConfirmedStatus(st)) {
        if (!_journalApproved) {
          try {
            await SezaOsRuntime.instance.recordApproved(
              transactionId: _journalTransactionId!,
              idempotencyKey: _paymentIdempotencyKey!,
              amountMinor: _journalAmountMinor!,
              rail: 'moncash',
              providerReference: ref,
            );
            _journalApproved = true;
          } on ReadinessBlockedException {
            if (!mounted) return;
            setState(() {
              _status =
                  "Paiement confirmé par MonCash, mais validation locale "
                  "bloquée. Contactez le support.";
              _statusOk = false;
            });
            return;
          }
        }
        _stopStatusPolling();
        setState(() {
          _status = "Dépôt MonCash confirmé. Wallet client crédité.";
          _statusOk = true;
          _checkoutUrl = null;
          _paymentIdempotencyKey = null;
          _journalTransactionId = null;
          _journalAmountMinor = null;
          _journalCreated = false;
          _journalSubmitted = false;
          _journalApproved = false;
        });
        return;
      }
      if (_isFailedStatus(st)) {
        _stopStatusPolling();
        if (_journalTransactionId != null &&
            _paymentIdempotencyKey != null &&
            _journalAmountMinor != null) {
          try {
            await SezaOsRuntime.instance.recordTerminalOutcome(
              transactionId: _journalTransactionId!,
              idempotencyKey: _paymentIdempotencyKey!,
              amountMinor: _journalAmountMinor!,
              rail: 'moncash',
              providerReference: ref,
              cancelled: st == "CANCELLED" || st == "CANCELED",
            );
          } catch (_) {
            // Keep the unresolved journal entry for support reconciliation.
          }
        }
        if (!silent) {
          setState(() {
            _status = st == "REJECTED"
                ? "Paiement MonCash rejeté."
                : st == "CANCELLED" || st == "CANCELED"
                ? "Paiement MonCash annulé."
                : "Paiement MonCash échoué ($st).";
            _statusOk = false;
            _checkoutUrl = null;
            _paymentIdempotencyKey = null;
            _journalTransactionId = null;
            _journalAmountMinor = null;
            _journalCreated = false;
            _journalSubmitted = false;
            _journalApproved = false;
          });
        }
        return;
      }
      if (!silent) {
        setState(() {
          _status = "Statut actuel: ${st.isEmpty ? "PENDING" : st}";
          _statusOk = false;
        });
      }
    } on TimeoutException {
      if (!mounted || silent) return;
      setState(() {
        _status = "Timeout vérification MonCash.";
        _statusOk = false;
      });
    } catch (_) {
      if (!mounted || silent) return;
      setState(() {
        _status = "Erreur réseau vérification MonCash.";
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _loadingStatus = false);
    }
  }

  Future<void> _rejectPayment() async {
    final ref = (_reference ?? "").trim();
    if (ref.isEmpty) return;
    if (mounted) setState(() => _rejectingStatus = true);

    try {
      final uri = Uri.parse(
        "$apiBase/api/moncash/cancel?ref=${Uri.encodeQueryComponent(ref)}&resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&raw=1",
      );
      await http.get(uri).timeout(const Duration(seconds: 12));
    } catch (_) {
      // Keep local reject state even if cancel endpoint is unreachable.
    } finally {
      if (_journalTransactionId != null &&
          _paymentIdempotencyKey != null &&
          _journalAmountMinor != null) {
        try {
          await SezaOsRuntime.instance.recordTerminalOutcome(
            transactionId: _journalTransactionId!,
            idempotencyKey: _paymentIdempotencyKey!,
            amountMinor: _journalAmountMinor!,
            rail: 'moncash',
            providerReference: ref,
            cancelled: true,
          );
        } catch (_) {
          // Keep the unresolved journal entry for support reconciliation.
        }
      }
      _stopStatusPolling();
      if (mounted) {
        setState(() {
          _reference = null;
          _status = "Paiement MonCash rejeté.";
          _statusOk = false;
          _checkoutUrl = null;
          _rejectingStatus = false;
          _paymentIdempotencyKey = null;
          _journalTransactionId = null;
          _journalAmountMinor = null;
          _journalCreated = false;
          _journalSubmitted = false;
          _journalApproved = false;
        });
      }
    }
  }

  Future<void> _openCheckoutOnDevice() async {
    final link = Uri.tryParse(_checkoutUrl ?? '');
    if (link == null) return;
    final opened = await launchUrl(link, mode: LaunchMode.externalApplication);
    if (!mounted || opened) return;
    setState(() {
      _status = "Impossible d’ouvrir MonCash sur cet appareil.";
      _statusOk = false;
    });
  }

  Future<void> _confirmRejectAndExit() async {
    final hasPendingReference = (_reference ?? "").trim().isNotEmpty;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: card,
          title: const Text(
            "Quitter Cash-In MonCash ?",
            style: TextStyle(color: ink),
          ),
          content: Text(
            hasPendingReference
                ? "Appuyez sur Reject pour annuler ce paiement et revenir au module MonCash."
                : "Appuyez sur Reject pour revenir au module MonCash.",
            style: const TextStyle(color: muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text("Rester"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text("Reject"),
            ),
          ],
        );
      },
    );

    if (shouldExit != true || !mounted) return;
    if (hasPendingReference) {
      await _rejectPayment();
      if (!mounted) return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_confirmRejectAndExit());
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          iconTheme: const IconThemeData(color: moncashOrange),
          title: const Text(
            "Cash-In (Dépôt MonCash)",
            style: TextStyle(color: ink, fontWeight: FontWeight.w900),
          ),
          actions: [
            TextButton(
              onPressed: _loadingMerchant ? null : _loadMerchantStatus,
              child: const Text("Refresh"),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: stroke),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _merchantConfigured
                        ? "Merchant connecté ($_merchantSource)"
                        : "Merchant non connecté",
                    style: TextStyle(
                      color: _merchantConfigured
                          ? const Color(0xFF166534)
                          : const Color(0xFF991B1B),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("Montant HTG"),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("Numéro MonCash (509XXXXXXXX)"),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (_loadingQuote || _loadingPay)
                              ? null
                              : _loadQuote,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: stroke),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _loadingQuote
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.calculate_rounded,
                                  color: moncashOrange,
                                ),
                          label: const Text(
                            "Préparer",
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _orangeButton(
                          onTap: (_loadingPay || _loadingQuote)
                              ? null
                              : _startPayment,
                          child: _loadingPay
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  "Confirmer dépôt",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: (_loadingPay || _loadingQuote)
                          ? null
                          : _confirmRejectAndExit,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: stroke),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        "Annuler",
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  if (_feeHTG != null || _netHTG != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F5EF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFEDE5D9)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Frais: ${(_feeHTG ?? 0).toStringAsFixed(2)} HTG",
                            style: const TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            "Net wallet: ${(_netHTG ?? 0).toStringAsFixed(2)} HTG",
                            style: const TextStyle(
                              color: Color(0xFF166534),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (_feePercent != null)
                            Text(
                              "Fee %: ${_feePercent!.toStringAsFixed(2)} • Min fee: ${(_minFeeHTG ?? 0).toStringAsFixed(2)} HTG",
                              style: const TextStyle(
                                color: muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if ((_checkoutUrl ?? "").isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: stroke),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            "Scannez avec le téléphone du client",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 12),
                          QrImageView(
                            data: _checkoutUrl!,
                            version: QrVersions.auto,
                            size: 230,
                            backgroundColor: Colors.white,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Référence: ${_reference ?? '—'}",
                            style: const TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _openCheckoutOnDevice,
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text(
                              "Ouvrir MonCash sur cet appareil",
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            "Le reçu devient disponible seulement après "
                            "confirmation MonCash.",
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if ((_reference ?? "").trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        alignment: WrapAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: (_loadingStatus || _rejectingStatus)
                                ? null
                                : _refreshStatus,
                            icon: _loadingStatus
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.refresh_rounded,
                                    color: moncashOrange,
                                  ),
                            label: const Text(
                              "Vérifier",
                              style: TextStyle(
                                color: moncashOrange,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: (_loadingStatus || _rejectingStatus)
                                ? null
                                : _rejectPayment,
                            icon: _rejectingStatus
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.cancel_rounded,
                                    color: Color(0xFFDC2626),
                                  ),
                            label: const Text(
                              "Reject",
                              style: TextStyle(
                                color: Color(0xFFDC2626),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_status != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _status!,
                      style: TextStyle(
                        color: _statusOk
                            ? const Color(0xFF166534)
                            : const Color(0xFF991B1B),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MoncashRetraitScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String sessionToken;
  final String? initialMode;
  final String? initialPhone;
  final bool lockMode;
  final bool lockPhone;
  final String sourceLabel;

  const MoncashRetraitScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.sessionToken = '',
    this.initialMode,
    this.initialPhone,
    this.lockMode = false,
    this.lockPhone = false,
    this.sourceLabel = "MonCash",
  });

  @override
  State<MoncashRetraitScreen> createState() => _MoncashRetraitScreenState();
}

class _MoncashRetraitScreenState extends State<MoncashRetraitScreen> {
  static const Color bg = Color(0xFFF8F5EF);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFE8E1D5);
  static const Color ink = Color(0xFF1F2937);
  static const Color muted2 = Color(0xFF9CA3AF);
  static const Color moncashOrange = Color(0xFFD8182B);
  static const Color orange2 = Color(0xFFEF4444);

  final String apiBase = SezaBackendConfig.apiBase;

  late final SezaApiClient _api = SezaApiClient(
    baseUrl: apiBase,
    sessionToken: widget.sessionToken,
    resellerId: widget.resellerId,
    defaultTimeout: const Duration(seconds: 25),
  );
  String? _cashoutIdempotencyKey;

  final _amountController = TextEditingController();
  final _feeController = TextEditingController(text: "0");
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();

  bool _loading = false;
  String? _status;
  bool _statusOk = false;
  String _cashoutMode = "api"; // api | manual
  bool _rejectingCashout = false;
  String? _cashoutReference;
  Timer? _cashoutStatusTimer;
  int _cashoutStatusChecks = 0;
  bool _accountConfigured = false;
  bool _payoutConfigured = false;
  String _moncashEnv = "—";
  String _backendPayoutMode = "—";
  String _merchantSource = "—";
  bool _statusMetaLoading = false;
  String? _statusMetaError;

  String _normalizePhone(String raw) {
    var digits = raw.trim().replaceAll(RegExp(r"\D"), "");
    if (digits.length == 8) digits = "509$digits";
    return digits;
  }

  bool get _lockedManualCashout =>
      widget.lockMode && widget.initialMode == "manual";

  bool get _phoneLocked => widget.lockPhone && _phoneController.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.initialMode == "manual") {
      _cashoutMode = "manual";
    }
    final initialPhone = _normalizePhone(widget.initialPhone ?? "");
    if (initialPhone.isNotEmpty) {
      _phoneController.text = initialPhone;
    }
    _loadAccountStatus();
  }

  @override
  void dispose() {
    _cashoutStatusTimer?.cancel();
    _amountController.dispose();
    _feeController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  InputDecoration _inputDeco(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted2, fontWeight: FontWeight.w800),
      filled: true,
      fillColor: const Color(0xFFF8F5EF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: moncashOrange, width: 1.6),
      ),
    );
  }

  Widget _orangeButton({required VoidCallback? onTap, required Widget child}) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(colors: [moncashOrange, orange2]),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {"ok": false, "error": "Réponse JSON invalide."};
    } catch (_) {
      return {"ok": false, "error": "Réponse non-JSON (${resp.statusCode})."};
    }
  }

  Future<void> _loadAccountStatus({bool silent = true}) async {
    if (!silent && mounted) {
      setState(() => _statusMetaLoading = true);
    }
    final endpoints = <String>[
      "/api/pos/moncash/account-status",
      "/api/reseller/moncash/account-status",
    ];

    Map<String, dynamic>? data;
    String? lastErr;
    for (final ep in endpoints) {
      try {
        final uri = Uri.parse(
          "$apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}",
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded["ok"] == true) {
          data = decoded;
          break;
        }
        lastErr = (decoded["error"] ?? "HTTP ${resp.statusCode} sur $ep")
            .toString();
      } catch (e) {
        lastErr = e.toString();
      }
    }

    if (!mounted) return;
    if (data == null) {
      setState(() {
        _statusMetaError =
            lastErr ?? "Impossible de charger le statut backend.";
        _statusMetaLoading = false;
      });
      return;
    }

    final backendMode = (data["payoutMode"] ?? "—")
        .toString()
        .trim()
        .toLowerCase();
    final env = (data["env"] ?? "—").toString().trim();
    final source = (data["source"] ?? "—").toString().trim();
    final merchantPhone = _normalizePhone(
      (data["merchantPhone"] ?? data["moncashPhone"] ?? "").toString(),
    );
    final accountConfigured = data["configured"] == true;
    final payoutConfigured = data["payoutConfigured"] == true;

    setState(() {
      if (widget.lockPhone &&
          _phoneController.text.trim().isEmpty &&
          merchantPhone.isNotEmpty) {
        _phoneController.text = merchantPhone;
      }
      _accountConfigured = accountConfigured;
      _payoutConfigured = payoutConfigured;
      _backendPayoutMode = backendMode.isEmpty ? "—" : backendMode;
      _moncashEnv = env.isEmpty ? "—" : env;
      _merchantSource = source.isEmpty ? "—" : source;
      _statusMetaError = null;
      _statusMetaLoading = false;

      if (_lockedManualCashout) {
        _cashoutMode = "manual";
      } else {
        if (_backendPayoutMode == "manual_only") _cashoutMode = "manual";
        if (_backendPayoutMode == "api_only") _cashoutMode = "api";
        if (!_payoutConfigured && _cashoutMode == "api") {
          _cashoutMode = "manual";
        }
      }
    });
  }

  String _normalizeCashoutStatus(dynamic raw) {
    final s = (raw ?? "").toString().trim().toUpperCase();
    if (s.isEmpty) return "";
    if (s == "SUCCESS" || s == "CONFIRMED" || s == "PAID") return "SUCCESS";
    if (s == "FAILED" || s == "REJECTED" || s == "CANCELLED") return "FAILED";
    if (s == "PENDING" || s == "PROCESSING" || s == "SUBMITTED") {
      return "PENDING";
    }
    return s;
  }

  bool _isCashoutSuccessStatus(String st) => st == "SUCCESS";

  bool _isCashoutFailedStatus(String st) => st == "FAILED";

  void _stopCashoutStatusPolling() {
    _cashoutStatusTimer?.cancel();
    _cashoutStatusTimer = null;
  }

  void _startCashoutStatusPolling() {
    _cashoutStatusChecks = 0;
    _stopCashoutStatusPolling();
    _cashoutStatusTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      _cashoutStatusChecks += 1;
      if (_cashoutStatusChecks > 20) {
        _stopCashoutStatusPolling();
        return;
      }
      _verifyCashoutStatus(silent: true);
    });
  }

  Future<void> _verifyCashoutStatus({bool silent = false}) async {
    final ref = (_cashoutReference ?? "").trim();
    if (ref.isEmpty) {
      if (!silent && mounted) {
        setState(() {
          _status = "Aucune référence retrait à vérifier.";
          _statusOk = false;
        });
      }
      return;
    }

    final endpoints = <String>[
      "/api/pos/moncash/cashout-status/${Uri.encodeComponent(ref)}",
      "/api/reseller/moncash/cashout-status/${Uri.encodeComponent(ref)}",
    ];

    Map<String, dynamic>? data;
    String? lastErr;
    for (final ep in endpoints) {
      try {
        final uri = Uri.parse(
          "$apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&verify=1",
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded["ok"] == true) {
          data = decoded;
          break;
        }
        lastErr = (decoded["error"] ?? "HTTP ${resp.statusCode} sur $ep")
            .toString();
      } catch (e) {
        lastErr = e.toString();
      }
    }

    if (data == null) {
      if (!silent && mounted) {
        setState(() {
          _status = lastErr ?? "Erreur vérification retrait MonCash.";
          _statusOk = false;
        });
      }
      return;
    }

    final cashout = (data["cashout"] is Map)
        ? (data["cashout"] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final st = _normalizeCashoutStatus(
      data["status"] ?? cashout["status"] ?? data["verifyState"],
    );
    final bal =
        (data["prefundBalanceHTG"] as num?)?.toDouble() ??
        (data["moncashBalanceHTG"] as num?)?.toDouble() ??
        (data["balanceHTG"] as num?)?.toDouble();
    final walletDebited =
        data["walletDebited"] == true ||
        ((cashout["wallet_debited_ts"] as num?)?.toInt() ?? 0) > 0;
    final gatewayTx = (cashout["gateway_txid"] ?? data["transactionId"] ?? "")
        .toString();

    if (!mounted) return;
    if (_isCashoutSuccessStatus(st)) {
      _stopCashoutStatusPolling();
      setState(() {
        _status =
            "Retrait confirmé${gatewayTx.isEmpty ? "" : " ($gatewayTx)"}${walletDebited ? " • Wallet débité" : ""}${bal == null ? "" : " • Solde prefund ${bal.toStringAsFixed(2)} HTG"}";
        _statusOk = true;
      });
      return;
    }

    if (_isCashoutFailedStatus(st)) {
      _stopCashoutStatusPolling();
      setState(() {
        _status = "Retrait échoué${gatewayTx.isEmpty ? "" : " ($gatewayTx)"}";
        _statusOk = false;
      });
      return;
    }

    if (!silent) {
      setState(() {
        _status = "Statut retrait: ${st.isEmpty ? "PENDING" : st}";
        _statusOk = false;
      });
    }
  }

  Future<void> _rejectCashoutReference() async {
    final ref = (_cashoutReference ?? "").trim();
    if (ref.isEmpty) return;
    if (mounted) setState(() => _rejectingCashout = true);

    try {
      final uri = Uri.parse(
        "$apiBase/api/moncash/cancel?ref=${Uri.encodeQueryComponent(ref)}&resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&raw=1",
      );
      await http.get(uri).timeout(const Duration(seconds: 12));
    } catch (_) {
      // Keep local reject state even if cancel endpoint is unreachable.
    } finally {
      _stopCashoutStatusPolling();
      if (mounted) {
        setState(() {
          _cashoutReference = null;
          _status = "Retrait MonCash rejeté.";
          _statusOk = false;
          _rejectingCashout = false;
        });
      }
    }
  }

  Future<void> _confirmRejectAndExit() async {
    final hasPendingReference = (_cashoutReference ?? "").trim().isNotEmpty;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: card,
          title: const Text(
            "Quitter Cash-Out MonCash ?",
            style: TextStyle(color: ink),
          ),
          content: Text(
            hasPendingReference
                ? "Appuyez sur Reject pour rejeter ce retrait et revenir au module MonCash."
                : "Appuyez sur Reject pour revenir au module MonCash.",
            style: const TextStyle(color: muted2),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text("Rester"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text("Reject"),
            ),
          ],
        );
      },
    );

    if (shouldExit != true || !mounted) return;
    if (hasPendingReference) {
      await _rejectCashoutReference();
      if (!mounted) return;
    }
    Navigator.pop(context);
  }

  Future<void> _submit() async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(",", "."),
    );
    final fee =
        double.tryParse(_feeController.text.trim().replaceAll(",", ".")) ?? 0;
    String phone = _phoneController.text.trim().replaceAll(RegExp(r"\D"), "");
    final otp = _otpController.text.trim();
    if (phone.isNotEmpty && phone.length == 8) phone = "509$phone";

    if (amount == null || amount <= 0) {
      setState(() {
        _status = "Montant retrait invalide.";
        _statusOk = false;
      });
      return;
    }
    if (fee < 0) {
      setState(() {
        _status = "Frais invalide.";
        _statusOk = false;
      });
      return;
    }
    if (_cashoutMode == "api" && phone.isEmpty) {
      setState(() {
        _status = "Téléphone client requis en mode API MonCash.";
        _statusOk = false;
      });
      return;
    }
    if (phone.isNotEmpty && (phone.length != 11 || !phone.startsWith("509"))) {
      setState(() {
        _status = "Numéro client invalide. Utilisez 509XXXXXXXX.";
        _statusOk = false;
      });
      return;
    }
    if (otp.isNotEmpty && !RegExp(r"^\d{4,8}$").hasMatch(otp)) {
      setState(() {
        _status = "OTP invalide. Utilisez 4 à 8 chiffres.";
        _statusOk = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _status = null;
    });
    _stopCashoutStatusPolling();
    try {
      final payload = <String, dynamic>{
        "resellerId": widget.resellerId,
        "agentName": widget.agentName,
        "amountHTG": amount,
        "feeHTG": fee,
        "customerPhone": phone,
        "customerName": _nameController.text.trim(),
        "notes": _notesController.text.trim(),
        "mode": _cashoutMode,
        "source": widget.sourceLabel,
        "sourceLocked": _lockedManualCashout,
      };
      if (otp.isNotEmpty) {
        payload["customerOtp"] = otp;
        payload["otp"] = otp;
      }

      _cashoutIdempotencyKey ??= SezaApiClient.newIdempotencyKey();
      payload["idempotencyKey"] = _cashoutIdempotencyKey;

      final endpoints = <String>[
        "/api/pos/moncash/cashout",
        "/api/reseller/moncash/cashout",
      ];
      Map<String, dynamic>? data;
      String? lastErr;

      try {
        final result = await _api.postOnce(
          endpoints: endpoints,
          body: payload,
          idempotencyKey: _cashoutIdempotencyKey!,
        );
        data = result.body;
      } on SezaApiException catch (e) {
        lastErr = e.message;
        final failBody = e.body ?? const <String, dynamic>{};
        final cashoutFail = (failBody["cashout"] is Map)
            ? (failBody["cashout"] as Map).cast<String, dynamic>()
            : const <String, dynamic>{};
        final refFail = (cashoutFail["reference"] ?? "").toString();
        if (refFail.isNotEmpty) _cashoutReference = refFail;
      }

      if (!mounted) return;
      if (data == null) {
        setState(() {
          _status = lastErr ?? "Échec enregistrement retrait.";
          _statusOk = false;
        });
        return;
      }
      final cashout = (data["cashout"] is Map)
          ? (data["cashout"] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};
      final ref = (cashout["reference"] ?? "").toString();
      _cashoutReference = ref.isEmpty ? _cashoutReference : ref;
      final bal =
          (data["prefundBalanceHTG"] as num?)?.toDouble() ??
          (data["moncashBalanceHTG"] as num?)?.toDouble() ??
          (data["balanceHTG"] as num?)?.toDouble();
      final payoutMode = (data["payoutMode"] ?? _cashoutMode)
          .toString()
          .toLowerCase();
      final st = _normalizeCashoutStatus(data["status"] ?? cashout["status"]);
      final walletDebited =
          data["walletDebited"] == true ||
          ((cashout["wallet_debited_ts"] as num?)?.toInt() ?? 0) > 0;
      setState(() {
        if (_isCashoutSuccessStatus(st)) {
          _status =
              "Retrait ${payoutMode == "manual" ? "manuel" : "API"} confirmé${ref.isEmpty ? "" : " ($ref)"}${walletDebited ? " • Wallet débité" : ""}${bal == null ? "" : " • Solde prefund ${bal.toStringAsFixed(2)} HTG"}";
          _statusOk = true;
        } else if (_isCashoutFailedStatus(st)) {
          _status = "Retrait échoué${ref.isEmpty ? "" : " ($ref)"}";
          _statusOk = false;
        } else {
          _status =
              "Retrait soumis${ref.isEmpty ? "" : " ($ref)"} • Statut ${st.isEmpty ? "PENDING" : st}";
          _statusOk = false;
        }
        _amountController.clear();
        _feeController.text = "0";
        _phoneController.clear();
        _otpController.clear();
        _nameController.clear();
        _notesController.clear();
        _cashoutIdempotencyKey = null;
      });
      if (payoutMode == "api" &&
          !_isCashoutSuccessStatus(st) &&
          !_isCashoutFailedStatus(st)) {
        _startCashoutStatusPolling();
      } else {
        _stopCashoutStatusPolling();
      }
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _status = "Timeout retrait. Réessayez.";
        _statusOk = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = "Erreur réseau retrait.";
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_confirmRejectAndExit());
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          iconTheme: const IconThemeData(color: moncashOrange),
          title: const Text(
            "Cash-Out (Retrait MonCash)",
            style: TextStyle(color: ink, fontWeight: FontWeight.w900),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: stroke),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F5EF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEDE5D9)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                "Statut backend MonCash",
                                style: TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _loading || _statusMetaLoading
                                  ? null
                                  : () {
                                      _loadAccountStatus(silent: false);
                                    },
                              icon: _statusMetaLoading
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text("Refresh"),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Env: ${_moncashEnv.toUpperCase()}",
                          style: const TextStyle(
                            color: Color(0xFF374151),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          "Compte merchant: ${_accountConfigured ? "connecté" : "non connecté"} • source: ${_merchantSource.isEmpty ? "—" : _merchantSource}",
                          style: const TextStyle(
                            color: Color(0xFF374151),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          "Payout API: ${_payoutConfigured ? "configuré" : "non configuré"} • mode backend: ${_backendPayoutMode.isEmpty ? "—" : _backendPayoutMode}",
                          style: const TextStyle(
                            color: Color(0xFF374151),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (_statusMetaError != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            _statusMetaError!,
                            style: const TextStyle(
                              color: Color(0xFF991B1B),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    "Mode de retrait",
                    style: TextStyle(color: ink, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  if (_lockedManualCashout)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFED7AA)),
                      ),
                      child: const Text(
                        "Manuel verrouillé: cette opération reste hors app MonCash.",
                        style: TextStyle(
                          color: Color(0xFF9A3412),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text("API MonCash"),
                          selected: _cashoutMode == "api",
                          onSelected: _loading
                              ? null
                              : (_) {
                                  setState(() => _cashoutMode = "api");
                                },
                        ),
                        ChoiceChip(
                          label: const Text("Manuel"),
                          selected: _cashoutMode == "manual",
                          onSelected: _loading
                              ? null
                              : (_) {
                                  setState(() => _cashoutMode = "manual");
                                  _stopCashoutStatusPolling();
                                },
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Text(
                    _lockedManualCashout
                        ? "Source verrouillée: ${widget.sourceLabel}. Le vendeur ne peut pas changer la provenance dans ce flux."
                        : _cashoutMode == "api"
                        ? "API: envoie au wallet client MonCash puis débit wallet interne."
                        : "Manuel: vous payez le client en cash et on enregistre l’opération.",
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_cashoutMode == "api" && !_payoutConfigured) ...[
                    const SizedBox(height: 6),
                    const Text(
                      "Champ visible: payout API non configuré sur le backend. Passez en mode Manuel ou configurez le merchant.",
                      style: TextStyle(
                        color: Color(0xFF991B1B),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("Montant HTG"),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    initialValue: widget.sourceLabel,
                    enabled: false,
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("Source des fonds"),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _feeController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("Frais HTG"),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phoneController,
                    enabled: !_phoneLocked,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco(
                      _phoneLocked
                          ? "Téléphone MonCash auto"
                          : _cashoutMode == "api"
                          ? "Téléphone client (509XXXXXXXX) • requis"
                          : widget.lockPhone
                          ? "Téléphone MonCash auto si configuré"
                          : "Téléphone client (509XXXXXXXX) • optionnel",
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("OTP confirmation (optionnel)"),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("Nom client (optionnel)"),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesController,
                    style: const TextStyle(color: Colors.black),
                    decoration: _inputDeco("Notes (optionnel)"),
                  ),
                  const SizedBox(height: 10),
                  _orangeButton(
                    onTap: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            "Confirmer retrait",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: (_loading || _rejectingCashout)
                          ? null
                          : _confirmRejectAndExit,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: stroke),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        "Annuler",
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  if (_cashoutReference != null &&
                      _cashoutReference!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: (_loading || _rejectingCashout)
                              ? null
                              : () {
                                  _verifyCashoutStatus();
                                },
                          icon: const Icon(Icons.verified_rounded),
                          label: Text(
                            "Vérifier statut (${_cashoutReference!.trim()})",
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: (_loading || _rejectingCashout)
                              ? null
                              : _rejectCashoutReference,
                          icon: _rejectingCashout
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.cancel_rounded,
                                  color: Color(0xFFDC2626),
                                ),
                          label: const Text(
                            "Reject",
                            style: TextStyle(
                              color: Color(0xFFDC2626),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_status != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _status!,
                      style: TextStyle(
                        color: _statusOk
                            ? const Color(0xFF166534)
                            : const Color(0xFF991B1B),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _MoncashHistoryFilter { today, last7Days, last30Days }

class MoncashHistoryScreen extends StatefulWidget {
  final String resellerId;

  const MoncashHistoryScreen({super.key, required this.resellerId});

  @override
  State<MoncashHistoryScreen> createState() => _MoncashHistoryScreenState();
}

class _MoncashHistoryScreenState extends State<MoncashHistoryScreen> {
  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFD8E0EE);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color moncashRed = Color(0xFFD8182B);
  static const Color actionBlue = Color(0xFF2563EB);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color dangerRed = Color(0xFFDC2626);
  static const Color warningAmber = Color(0xFFD97706);

  final String apiBase = SezaBackendConfig.apiBase;

  bool _loading = true;
  String? _reprintingTxId;
  _MoncashHistoryFilter _filter = _MoncashHistoryFilter.today;
  List<Map<String, dynamic>> _recharges = const [];
  List<Map<String, dynamic>> _cashouts = const [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Reponse JSON invalide.'};
    } catch (_) {
      return {'ok': false, 'error': 'Reponse non-JSON (${resp.statusCode}).'};
    }
  }

  DateTime? _parseDate(Map<String, dynamic> row) {
    final ts = row['created_ts'] ?? row['updated_ts'] ?? row['timestamp'];
    if (ts is num) {
      final n = ts.toInt();
      if (n > 0) {
        final ms = n > 1000000000000 ? n : n * 1000;
        return DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
      }
    }

    final txt = (row['created_at'] ?? row['createdAt'] ?? row['date'] ?? '')
        .toString()
        .trim();
    if (txt.isEmpty) return null;
    return DateTime.tryParse(txt)?.toLocal();
  }

  bool _withinFilter(DateTime dt) {
    final now = DateTime.now();
    final startToday = DateTime(now.year, now.month, now.day);
    switch (_filter) {
      case _MoncashHistoryFilter.today:
        return !dt.isBefore(startToday);
      case _MoncashHistoryFilter.last7Days:
        return !dt.isBefore(now.subtract(const Duration(days: 7)));
      case _MoncashHistoryFilter.last30Days:
        return !dt.isBefore(now.subtract(const Duration(days: 30)));
    }
  }

  Color _statusColor(String status) {
    final st = status.toUpperCase().trim();
    if (const <String>{
      'SUCCESS',
      'SUCCESSFUL',
      'SUCCEEDED',
      'COMPLETED',
      'COMPLETE',
      'PAID',
      'CONFIRMED',
      'APPROVED',
    }.contains(st)) {
      return successGreen;
    }
    if (const <String>{
      'FAILED',
      'REJECTED',
      'CANCELLED',
      'CANCELED',
      'ERROR',
      'DECLINED',
      'VOID',
      'EXPIRED',
    }.contains(st)) {
      return dangerRed;
    }
    return warningAmber;
  }

  Color _typeColor(String type) {
    final t = type.trim().toUpperCase();
    if (t == 'CASH-IN') return const Color(0xFF0EA5E9);
    if (t == 'CASH-OUT') return const Color(0xFF2563EB);
    if (t == 'TRANSFER') return const Color(0xFF7C3AED);
    if (t == 'PAYMENT') return const Color(0xFF059669);
    return const Color(0xFF475569);
  }

  String _normalizeMsisdn(dynamic raw) {
    final src = (raw ?? '').toString().trim();
    final digits = src.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 8) return '509$digits';
    if (digits.length == 11 && digits.startsWith('509')) return digits;
    if (src.startsWith('+') && src.length > 1) return src.substring(1);
    return digits;
  }

  Future<void> _reprintLabel(Map<String, dynamic> tx) async {
    final txId = (tx['txId'] ?? '').toString().trim();
    final key = txId.isEmpty
        ? 'tx_${DateTime.now().millisecondsSinceEpoch}'
        : txId;
    setState(() => _reprintingTxId = key);

    try {
      final raw = (tx['raw'] is Map)
          ? (tx['raw'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};
      final type = (tx['type'] ?? 'Transaction').toString();
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0;
      final status = (tx['status'] ?? 'PENDING').toString();
      final createdAt =
          (tx['date'] as DateTime?) ?? _parseDate(raw) ?? DateTime.now();

      final msisdn = _normalizeMsisdn(
        raw['msisdn'] ??
            raw['phone'] ??
            raw['customer_phone'] ??
            raw['payer_phone'],
      );

      final receipt = SezaReceipt(
        businessName: 'MonCash Agent',
        accountLabel: 'MonCash',
        createdAt: createdAt,
        agentName: 'MonCash Agent',
        resellerId: widget.resellerId,
        accessCode: 'MONCASH',
        msisdn: msisdn,
        operatorName: type,
        clientAmountHTG: amount,
        sentAmountHTG: amount,
        receivedAmountHTG: amount,
        txnId: txId,
        status: status,
      );

      final printed = await SezaThermalPrinter.printReceipt(receipt);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            printed
                ? 'Label reprinted.'
                : (SezaThermalPrinter.lastError ?? 'Printer unavailable.'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reprint failed.')));
    } finally {
      if (mounted) setState(() => _reprintingTxId = null);
    }
  }

  String _detectTxType(Map<String, dynamic> row, {required bool cashout}) {
    final markers = [
      row['type'],
      row['kind'],
      row['service'],
      row['saleType'],
      row['sale_type'],
      row['operationType'],
      row['operation_type'],
      row['category'],
      row['channel'],
      row['notes'],
      row['description'],
      row['label'],
    ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');

    if (markers.contains('merchant') ||
        markers.contains('payment') ||
        markers.contains('paiement')) {
      return 'Payment';
    }
    if (markers.contains('send money') ||
        markers.contains('transfer') ||
        markers.contains('transfert') ||
        markers.contains('wallet_to_wallet')) {
      return 'Transfer';
    }
    return cashout ? 'Cash-Out' : 'Cash-In';
  }

  List<Map<String, dynamic>> _combinedFilteredTransactions() {
    final out = <Map<String, dynamic>>[];

    for (final r in _recharges) {
      final date = _parseDate(r);
      if (date == null || !_withinFilter(date)) continue;
      out.add({
        'txId':
            (r['moncash_reference'] ??
                    r['reference'] ??
                    r['gateway_txid'] ??
                    r['transaction_id'] ??
                    r['id'] ??
                    '')
                .toString(),
        'type': _detectTxType(r, cashout: false),
        'amount': (r['amount_htg'] as num?)?.toDouble() ?? 0,
        'status': (r['status'] ?? r['payment_status'] ?? '')
            .toString()
            .toUpperCase(),
        'date': date,
        'raw': r,
      });
    }

    for (final r in _cashouts) {
      final date = _parseDate(r);
      if (date == null || !_withinFilter(date)) continue;
      out.add({
        'txId':
            (r['reference'] ??
                    r['moncash_reference'] ??
                    r['gateway_txid'] ??
                    r['transaction_id'] ??
                    r['id'] ??
                    '')
                .toString(),
        'type': _detectTxType(r, cashout: true),
        'amount': (r['amount_htg'] as num?)?.toDouble() ?? 0,
        'status': (r['status'] ?? r['payment_status'] ?? '')
            .toString()
            .toUpperCase(),
        'date': date,
        'raw': r,
      });
    }

    out.sort((a, b) {
      final da =
          (a['date'] as DateTime?) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db =
          (b['date'] as DateTime?) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });

    return out;
  }

  String _filterLabel(_MoncashHistoryFilter f) {
    switch (f) {
      case _MoncashHistoryFilter.today:
        return 'Today';
      case _MoncashHistoryFilter.last7Days:
        return 'Last 7 days';
      case _MoncashHistoryFilter.last30Days:
        return 'Last 30 days';
    }
  }

  String _formatDate(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final rechargeUri = Uri.parse(
        '$apiBase/api/pos/moncash/recharges?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=100',
      );
      final cashoutUri = Uri.parse(
        '$apiBase/api/pos/moncash/cashouts?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}&limit=100',
      );

      final r1 = await http
          .get(rechargeUri)
          .timeout(const Duration(seconds: 20));
      final d1 = await _readJson(r1);
      final r2 = await http
          .get(cashoutUri)
          .timeout(const Duration(seconds: 20));
      final d2 = await _readJson(r2);

      if (!mounted) return;
      final recharges = (d1['recharges'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
      final cashouts = (d2['cashouts'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();

      setState(() {
        _recharges = recharges;
        _cashouts = cashouts;
      });
    } catch (_) {
      // Keep the old values when refresh fails.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _txCard(Map<String, dynamic> tx) {
    final txId = (tx['txId'] ?? '').toString();
    final type = (tx['type'] ?? '').toString();
    final amount = (tx['amount'] as num?)?.toDouble() ?? 0;
    final status = (tx['status'] ?? '').toString();
    final date = tx['date'] as DateTime?;
    final statusColor = _statusColor(status);
    final typeColor = _typeColor(type);
    final reprintKey = txId.trim().isEmpty
        ? 'tx_${date?.millisecondsSinceEpoch ?? 0}_$type'
        : txId.trim();
    final isReprinting = _reprintingTxId == reprintKey;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EAF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  txId.isEmpty ? 'Transaction' : txId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  type.isEmpty ? 'Transaction' : type,
                  style: TextStyle(
                    color: typeColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status.isEmpty ? 'PENDING' : status,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'HTG ${amount.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Color(0xFF1E293B),
              fontWeight: FontWeight.w900,
              fontSize: 15.5,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  date == null ? '--' : _formatDate(date),
                  style: const TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: isReprinting ? null : () => _reprintLabel(tx),
                style: TextButton.styleFrom(
                  foregroundColor: actionBlue,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                icon: isReprinting
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_rounded, size: 16),
                label: const Text(
                  'Reprint Label',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const Divider(height: 10, color: Color(0xFFE2E8F0)),
          const Text(
            'Label ready for thermal printer',
            style: TextStyle(
              color: Color(0xFF475569),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final txs = _combinedFilteredTransactions();

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: moncashRed),
        title: const Text(
          'Transaction History',
          style: TextStyle(color: ink, fontWeight: FontWeight.w900),
        ),
        actions: [
          TextButton(
            onPressed: _loading ? null : _refresh,
            child: const Text('Refresh'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stroke),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _MoncashHistoryFilter.values.map((f) {
                return ChoiceChip(
                  label: Text(_filterLabel(f)),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                  backgroundColor: const Color(0xFFD8182B),
                  selectedColor: const Color(0xFFB80F21),
                  side: const BorderSide(color: Color(0xFFD8182B)),
                  showCheckmark: false,
                  labelStyle: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${txs.length} transactions • ${_filterLabel(_filter)}',
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                if (_loading) ...[
                  const SizedBox(height: 14),
                  const Center(
                    child: CircularProgressIndicator(color: moncashRed),
                  ),
                ] else if (txs.isEmpty) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'No transactions found for this period.',
                    style: TextStyle(color: muted, fontWeight: FontWeight.w700),
                  ),
                ] else ...[
                  ...txs.map(_txCard),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MoncashMerchantLoginScreen extends StatefulWidget {
  final String resellerId;

  const MoncashMerchantLoginScreen({super.key, required this.resellerId});

  @override
  State<MoncashMerchantLoginScreen> createState() =>
      _MoncashMerchantLoginScreenState();
}

class _MoncashMerchantLoginScreenState
    extends State<MoncashMerchantLoginScreen> {
  static const Color bg = Color(0xFFF8F5EF);
  static const Color card = Color(0xFFFFFFFF);
  static const Color stroke = Color(0xFFE8E1D5);
  static const Color ink = Color(0xFF1F2937);
  static const Color muted = Color(0xFF6B7280);
  static const Color muted2 = Color(0xFF9CA3AF);
  static const Color moncashOrange = Color(0xFFD8182B);
  static const Color orange2 = Color(0xFFEF4444);

  final String apiBase = SezaBackendConfig.apiBase;

  final _clientIdController = TextEditingController();
  final _clientSecretController = TextEditingController();
  final _scopeController = TextEditingController(text: "read,write");

  bool _loading = false;
  bool _saving = false;
  bool _showSecret = false;
  bool _configured = false;
  String _source = "unknown";
  String? _status;
  bool _statusOk = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _clientIdController.dispose();
    _clientSecretController.dispose();
    _scopeController.dispose();
    super.dispose();
  }

  InputDecoration _inputDeco(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted2, fontWeight: FontWeight.w800),
      filled: true,
      fillColor: const Color(0xFFF8F5EF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: moncashOrange, width: 1.6),
      ),
    );
  }

  Widget _orangeButton({required VoidCallback? onTap, required Widget child}) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(colors: [moncashOrange, orange2]),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> _readJson(http.Response resp) async {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {"ok": false, "error": "Réponse JSON invalide."};
    } catch (_) {
      return {"ok": false, "error": "Réponse non-JSON (${resp.statusCode})."};
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final configEndpoints = <String>[
        "/api/pos/moncash/account-config",
        "/api/reseller/moncash/account-config",
      ];
      for (final ep in configEndpoints) {
        final uri = Uri.parse(
          "$apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}",
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode == 200 && data["ok"] == true) {
          final account = (data["account"] is Map)
              ? (data["account"] as Map).cast<String, dynamic>()
              : null;
          if (account != null) {
            _clientIdController.text = (account["clientId"] ?? "").toString();
            final scope = (account["scope"] ?? "").toString().trim();
            if (scope.isNotEmpty) _scopeController.text = scope;
          }
          break;
        }
      }

      final statusEndpoints = <String>[
        "/api/pos/moncash/account-status",
        "/api/reseller/moncash/account-status",
      ];
      for (final ep in statusEndpoints) {
        final uri = Uri.parse(
          "$apiBase$ep?resellerId=${Uri.encodeQueryComponent(widget.resellerId)}",
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 20));
        final data = await _readJson(resp);
        if (resp.statusCode == 200 && data["ok"] == true) {
          if (!mounted) return;
          setState(() {
            _configured = data["configured"] == true;
            _source = (data["source"] ?? "unknown").toString();
          });
          break;
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = "Impossible de charger les infos merchant.";
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final clientId = _clientIdController.text.trim();
    final clientSecret = _clientSecretController.text.trim();
    final scope = _scopeController.text.trim().isEmpty
        ? "read,write"
        : _scopeController.text.trim();

    if (clientId.isEmpty || clientSecret.isEmpty) {
      setState(() {
        _status = "Client ID et Client Secret sont requis.";
        _statusOk = false;
      });
      return;
    }

    setState(() {
      _saving = true;
      _status = null;
    });
    try {
      final payload = jsonEncode({
        "resellerId": widget.resellerId,
        "clientId": clientId,
        "clientSecret": clientSecret,
        "scope": scope,
        "isActive": true,
      });
      final endpoints = <String>[
        "/api/pos/moncash/account-config",
        "/api/reseller/moncash/account-config",
      ];
      Map<String, dynamic>? data;
      for (final ep in endpoints) {
        final uri = Uri.parse("$apiBase$ep");
        final resp = await http
            .post(
              uri,
              headers: {"Content-Type": "application/json"},
              body: payload,
            )
            .timeout(const Duration(seconds: 25));
        final decoded = await _readJson(resp);
        if (resp.statusCode == 200 && decoded["ok"] == true) {
          data = decoded;
          break;
        }
      }
      if (!mounted) return;
      if (data == null) {
        setState(() {
          _status = "Échec connexion merchant.";
          _statusOk = false;
        });
        return;
      }
      setState(() {
        _status = "Compte merchant enregistré.";
        _statusOk = true;
      });
      _clientSecretController.clear();
      await _load();
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _status = "Timeout enregistrement merchant.";
        _statusOk = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = "Erreur réseau enregistrement merchant.";
        _statusOk = false;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: moncashOrange),
        title: const Text(
          "Merchant Login",
          style: TextStyle(color: ink, fontWeight: FontWeight.w900),
        ),
        actions: [
          TextButton(
            onPressed: _loading ? null : _load,
            child: const Text("Refresh"),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _configured ? "Connecté ($_source)" : "Non connecté",
                  style: TextStyle(
                    color: _configured
                        ? const Color(0xFF166534)
                        : const Color(0xFF991B1B),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _clientIdController,
                  style: const TextStyle(color: Colors.black),
                  decoration: _inputDeco("Client ID MonCash"),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _clientSecretController,
                  obscureText: !_showSecret,
                  style: const TextStyle(color: Colors.black),
                  decoration: _inputDeco("Client Secret MonCash").copyWith(
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _showSecret = !_showSecret),
                      icon: Icon(
                        _showSecret ? Icons.visibility_off : Icons.visibility,
                        color: muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _scopeController,
                  style: const TextStyle(color: Colors.black),
                  decoration: _inputDeco("Scope (read,write)"),
                ),
                const SizedBox(height: 10),
                _orangeButton(
                  onTap: (_saving || _loading) ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          "Connect Merchant",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                ),
                if (_status != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _status!,
                    style: TextStyle(
                      color: _statusOk
                          ? const Color(0xFF166534)
                          : const Color(0xFF991B1B),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MoncashSimpleScreen extends StatelessWidget {
  final String title;
  final String message;

  const MoncashSimpleScreen({
    super.key,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F5EF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F5EF),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFFD8182B)),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFF1F2937),
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE8E1D5)),
          ),
          child: Text(
            message,
            style: const TextStyle(
              color: Color(0xFF374151),
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// POS RESELLER SCREEN
// - Send topup button ORANGE and icon changed to PLAY
// =====================================================
