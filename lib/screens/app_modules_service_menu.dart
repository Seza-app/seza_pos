part of 'app_modules.dart';

class ServiceMenuScreen extends StatelessWidget {
  final String resellerId;
  final String agentName;
  final String accessCode;
  final String token;
  final String sessionToken;
  final bool canTransfer;
  final Map<String, bool> serviceAccess;
  final double? walletBalanceHTG;

  const ServiceMenuScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    required this.accessCode,
    required this.token,
    String? sessionToken,
    required this.canTransfer,
    required this.serviceAccess,
    this.walletBalanceHTG,
  }) : sessionToken = sessionToken ?? token;

  static const Color bg = Color(0xFF020617);
  static const Color card = Color(0xFF0B1220);
  static const Color stroke = Color(0xFF1E293B);
  static const Color ink = Color(0xFFE5E7EB);
  static const Color muted = Color(0xFF94A3B8);
  static const Color moncashOrange = Color(0xFFF97316);
  static const Color comingSoon = Color(0xFFF59E0B);
  static final ValueNotifier<WalletMonitorSummary> walletMonitorSummary =
      ValueNotifier<WalletMonitorSummary>(const WalletMonitorSummary());

  bool _isServiceEnabled(String key) {
    if (serviceAccess.containsKey(key)) return serviceAccess[key] == true;
    if (key == 'transfert') return canTransfer;
    return true;
  }

  bool get _h10MockTopupEnabled =>
      !kReleaseMode && SezaBackendConfig.h10MockTopupEnabled;

  Future<void> _logout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Voulez-vous vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !context.mounted) return;
    await ResellerTrackingService.stop(
      token: token,
      sessionToken: sessionToken,
      resellerId: resellerId,
    );
    await SezaOsRuntime.instance.unbindAuthenticatedSession();
    await AuthSessionStore.clear();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  Future<void> _openExternalWalletApp(
    BuildContext context,
    ExternalWalletApp wallet,
  ) async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!context.mounted) return;
    final label = ExternalWalletAppLauncher.walletLabel(wallet);
    if (defaultTargetPlatform != TargetPlatform.android) {
      _showSnack(context, '$label payments are available on Android POS.');
      return;
    }
    try {
      final installed = await ExternalWalletAppLauncher.isInstalled(wallet);
      if (!context.mounted) return;
      if (!installed) {
        _showSnack(context, 'Set up $label payments on this device first.');
        return;
      }
      final monitorEnabled =
          await ExternalWalletAppLauncher.hasNotificationMonitorPermission();
      if (!context.mounted) return;
      if (!monitorEnabled) {
        _showSnack(
          context,
          'Enable Seza transaction monitor to auto-detect $label receipts.',
        );
      }
      final opened = await ExternalWalletAppLauncher.launch(wallet);
      if (!context.mounted) return;
      if (!opened) {
        _showSnack(context, '$label payments are not ready on this device.');
        return;
      }
      _showSnack(
        context,
        'Complete the $label payment, then return to Seza to record and print.',
      );
    } on PlatformException {
      if (!context.mounted) return;
      _showSnack(context, '$label payments are not ready on this device.');
    }
  }

  Future<void> _openProfile(BuildContext context) async {
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ResellerProfileScreen(resellerId: resellerId, agentName: agentName),
      ),
    );
  }

  void _showSnack(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openGatewayPlaceholder(
    BuildContext context,
    String gatewayName, {
    String? message,
    String? serviceKey,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ServicePlaceholderScreen(
          serviceName: 'Passerelle $gatewayName',
          resellerId: resellerId,
          serviceKey: serviceKey,
          message:
              message ??
              '$gatewayName sera disponible bientôt pour recharger le portefeuille.',
        ),
      ),
    );
  }

  Future<void> _handleAddMoneyGateway(
    BuildContext context,
    _AddMoneyGateway gateway,
  ) async {
    switch (gateway) {
      case _AddMoneyGateway.moncash:
        await _openMonCashAddMoneyOptions(context);
        break;
      case _AddMoneyGateway.natcash:
        await _openExternalWalletApp(context, ExternalWalletApp.natcash);
        break;
      case _AddMoneyGateway.stripe:
        _openGatewayPlaceholder(
          context,
          'Stripe',
          message: 'Stripe sera disponible bientôt.',
        );
        break;
      case _AddMoneyGateway.applePay:
        _openGatewayPlaceholder(
          context,
          'Apple Pay',
          message: 'Apple Pay sera disponible bientôt.',
        );
        break;
      case _AddMoneyGateway.paypal:
        _openGatewayPlaceholder(
          context,
          'PayPal',
          message: 'PayPal sera disponible bientôt.',
        );
        break;
      case _AddMoneyGateway.h10MockTopup:
        if (!_h10MockTopupEnabled) return;
        final input = await _showH10MockTopupControls(context);
        if (input == null || !context.mounted) return;
        final response = await http.post(
          Uri.parse('${SezaBackendConfig.apiBase}/test/h10/mock-topup'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(input),
        );
        if (!context.mounted) return;
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['ok'] != true) {
          _showSnack(
            context,
            'H10_MOCK_TOPUP refusé: ${data['error'] ?? 'erreur'}',
          );
          return;
        }
        await _showH10MockTopupResult(
          context,
          H10TestResult.fromResponse(
            data,
            requestedIdempotencyKey: input['idempotencyKey'] as String,
          ),
        );
        break;
    }
  }

  Future<void> _showH10MockTopupResult(
    BuildContext context,
    H10TestResult result,
  ) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(result.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('TEST-ONLY — no provider or settlement rail'),
            const SizedBox(height: 12),
            Text('Transaction ID: ${result.transactionId}'),
            Text('Idempotency key: ${result.idempotencyKey}'),
            Text('Durable state: ${result.finalStatus}'),
            Text('Execution: ${result.resultLabel}'),
            if (result.replayed) ...[
              const SizedBox(height: 8),
              const Text(
                'Original durable result returned; no new execution occurred.',
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<Map<String, dynamic>?> _showH10MockTopupControls(
    BuildContext context,
  ) async {
    final keyController = TextEditingController(
      text: 'h10-${DateTime.now().microsecondsSinceEpoch}',
    );
    var scenario = 'SUCCESS';
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('H10_MOCK_TOPUP — TEST_ONLY'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: scenario,
                decoration: const InputDecoration(labelText: 'Scenario'),
                items: const [
                  DropdownMenuItem(value: 'SUCCESS', child: Text('SUCCESS')),
                  DropdownMenuItem(
                    value: 'SIMULATED_ERROR',
                    child: Text('SIMULATED_ERROR'),
                  ),
                ],
                onChanged: (value) => setDialogState(() => scenario = value!),
              ),
              TextField(
                controller: keyController,
                decoration: const InputDecoration(labelText: 'Idempotency key'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final key = keyController.text.trim();
                if (key.isEmpty) return;
                Navigator.pop(dialogContext, {
                  'idempotencyKey': key,
                  'amountMinor': 100,
                  'currency': 'HTG',
                  'scenario': scenario,
                });
              },
              child: const Text('Run test'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMonCashAddMoneyOptions(BuildContext context) async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!context.mounted) return;
    final action = await showModalBottomSheet<_MonCashAddMoneyAction>(
      context: context,
      backgroundColor: card,
      barrierColor: Colors.black.withValues(alpha: 0.66),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        Widget option({
          required _MonCashAddMoneyAction value,
          required String title,
          required String subtitle,
          required IconData icon,
        }) {
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.pop(sheetContext, value),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: stroke),
                color: const Color(0xFF0A1020),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: moncashOrange.withValues(alpha: 0.16),
                    ),
                    child: Icon(icon, color: moncashOrange),
                  ),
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
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: muted.withValues(alpha: 0.95),
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: muted,
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MonCash',
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Choisissez comment traiter cette opération.',
                  style: TextStyle(
                    color: muted.withValues(alpha: 0.95),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                option(
                  value: _MonCashAddMoneyAction.openApp,
                  title: 'Ouvrir MonCash app',
                  subtitle: 'Lancer l’application officielle installée',
                  icon: Icons.open_in_new_rounded,
                ),
                const SizedBox(height: 8),
                option(
                  value: _MonCashAddMoneyAction.manualCashout,
                  title: 'Cash-out manuel Seza',
                  subtitle:
                      'Enregistrer hors app, débiter prefund et suivre le reçu',
                  icon: Icons.receipt_long_rounded,
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!context.mounted || action == null) return;
    switch (action) {
      case _MonCashAddMoneyAction.openApp:
        await _openExternalWalletApp(context, ExternalWalletApp.moncash);
        break;
      case _MonCashAddMoneyAction.manualCashout:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MoncashRetraitScreen(
              resellerId: resellerId,
              agentName: agentName,
              sessionToken: sessionToken,
              initialMode: 'manual',
              lockMode: true,
              lockPhone: true,
              sourceLabel: 'MonCash app / cash-out manuel Seza',
            ),
          ),
        );
        break;
    }
  }

  Future<void> _openAddMoney(BuildContext context) async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!context.mounted) return;
    final gateway = await showModalBottomSheet<_AddMoneyGateway>(
      context: context,
      isScrollControlled: true,
      backgroundColor: card,
      barrierColor: Colors.black.withValues(alpha: 0.66),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        Widget option(
          _AddMoneyGateway value, {
          required String title,
          required String subtitle,
          required IconData icon,
          required Color color,
          String? assetPath,
          String? badgeText,
          Color? badgeColor,
          Color? badgeTextColor,
        }) {
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.pop(sheetContext, value),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: stroke),
                color: const Color(0xFF0A1020),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: color.withValues(alpha: 0.16),
                    ),
                    child: assetPath == null
                        ? (badgeText == null
                              ? Icon(icon, color: color)
                              : Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          badgeColor ??
                                          color.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      badgeText,
                                      style: TextStyle(
                                        color: badgeTextColor ?? color,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ),
                                ))
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              assetPath,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Icon(icon, color: color),
                            ),
                          ),
                  ),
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
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: muted.withValues(alpha: 0.95),
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: muted,
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              12,
              14,
              16 + MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Ajoutez de l'argent",
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Choisissez une passerelle de paiement.',
                    style: TextStyle(
                      color: muted.withValues(alpha: 0.95),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_h10MockTopupEnabled) ...[
                    option(
                      _AddMoneyGateway.h10MockTopup,
                      title: 'H10_MOCK_TOPUP',
                      subtitle: 'TEST_ONLY — aucun fournisseur ni règlement',
                      icon: Icons.science_outlined,
                      color: const Color(0xFF22C55E),
                      badgeText: 'TEST',
                    ),
                    const SizedBox(height: 8),
                  ],
                  option(
                    _AddMoneyGateway.moncash,
                    title: 'MonCash',
                    subtitle: 'Paiement marchand',
                    icon: Icons.account_balance_wallet_rounded,
                    color: moncashOrange,
                    assetPath: 'assets/moncash.png',
                  ),
                  const SizedBox(height: 8),
                  option(
                    _AddMoneyGateway.natcash,
                    title: 'NatCash',
                    subtitle: 'Paiement marchand',
                    icon: Icons.payments_rounded,
                    color: const Color(0xFF22D3EE),
                    assetPath: 'assets/natcom.png',
                  ),
                  const SizedBox(height: 8),
                  option(
                    _AddMoneyGateway.stripe,
                    title: 'Stripe',
                    subtitle: 'Bientôt disponible',
                    icon: Icons.credit_card_rounded,
                    color: const Color(0xFF6366F1),
                    badgeText: 'STRIPE',
                    badgeColor: const Color(0xFF4F46E5),
                    badgeTextColor: Colors.white,
                  ),
                  const SizedBox(height: 8),
                  option(
                    _AddMoneyGateway.applePay,
                    title: 'Apple Pay',
                    subtitle: 'Bientôt disponible',
                    icon: Icons.phone_iphone_rounded,
                    color: const Color(0xFFA3A3A3),
                    badgeText: '',
                    badgeColor: const Color(0xFF111827),
                    badgeTextColor: Colors.white,
                  ),
                  const SizedBox(height: 8),
                  option(
                    _AddMoneyGateway.paypal,
                    title: 'PayPal',
                    subtitle: 'Bientôt disponible',
                    icon: Icons.account_balance_rounded,
                    color: const Color(0xFF38BDF8),
                    badgeText: 'PP',
                    badgeColor: const Color(0xFF1D4ED8),
                    badgeTextColor: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (!context.mounted || gateway == null) return;
    await _handleAddMoneyGateway(context, gateway);
  }

  Future<void> _openService(BuildContext context, String serviceName) async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!context.mounted) return;
    switch (serviceName) {
      case 'Moncash':
        await _openExternalWalletApp(context, ExternalWalletApp.moncash);
        break;
      case 'Carnet+':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                CarnetPlusScreen(resellerId: resellerId, agentName: agentName),
          ),
        );
        break;
      case 'Kanbizz':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => KanbizzScreen(
              resellerId: resellerId,
              agentName: agentName,
              sessionToken: sessionToken,
            ),
          ),
        );
        break;
      case 'Sol Dijital':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => KanbizzScreen(
              resellerId: resellerId,
              agentName: agentName,
              sessionToken: sessionToken,
              experience: KanbizzExperience.solDijital,
            ),
          ),
        );
        break;
      case 'Natcash':
        await _openExternalWalletApp(context, ExternalWalletApp.natcash);
        break;
      case 'Topup':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ResellerPOSScreen(
              resellerId: resellerId,
              agentName: agentName,
              accessCode: accessCode,
              token: token,
              sessionToken: sessionToken,
              canTransfer: canTransfer,
              serviceAccess: serviceAccess,
            ),
          ),
        );
        break;
      case 'SezaPay':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SezaPayZelleScreen(
              resellerId: resellerId,
              agentName: agentName,
              accessCode: accessCode,
              token: token,
            ),
          ),
        );
        break;
      case 'Tolocrypto':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TolocryptoScreen(
              vendorId: resellerId,
              agentName: agentName,
              accessCode: accessCode,
            ),
          ),
        );
        break;
      case 'Seza eSIM':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SezaEsimAiraloScreen(
              resellerId: resellerId,
              agentName: agentName,
              walletBalanceHTG: walletBalanceHTG,
            ),
          ),
        );
        break;
      case 'Examify':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                ExamifyScreen(resellerId: resellerId, agentName: agentName),
          ),
        );
        break;
      case 'Seza Boutik':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BoutikShopPosScreen(
              resellerId: resellerId,
              agentName: agentName,
            ),
          ),
        );
        break;
      case 'Wooliber':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                WooliberScreen(resellerId: resellerId, agentName: agentName),
          ),
        );
        break;
      case 'Ria Transfert':
        if (!canTransfer) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ria Transfer bientôt disponible pour ce compte.'),
            ),
          );
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PosTransferWebViewScreen(
              url:
                  '${SezaBackendConfig.apiBase}/pos_transfer.html?resellerId=${Uri.encodeComponent(accessCode.isNotEmpty ? accessCode : resellerId)}&agentName=${Uri.encodeComponent(agentName)}&service=${Uri.encodeComponent('Ria Cash Pickup')}',
              title: 'Ria Money Transfert',
              resellerId: resellerId,
              serviceKey: 'transfer',
            ),
          ),
        );
        break;
      case 'Flight Tracker':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SezaAirportConnectScreen(
              resellerId: resellerId,
              agentName: agentName,
              accessCode: accessCode,
              token: token,
              canTransfer: canTransfer,
              serviceAccess: serviceAccess,
              walletBalanceHTG: walletBalanceHTG,
            ),
          ),
        );
        break;
      default:
        final normalized = serviceName.trim().toLowerCase();
        String? serviceKey;
        switch (normalized) {
          case 'sogebank':
            serviceKey = 'sogebank';
            break;
          case 'unibank':
            serviceKey = 'unibank';
            break;
          default:
            serviceKey = null;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ServicePlaceholderScreen(
              serviceName: serviceName,
              resellerId: resellerId,
              serviceKey: serviceKey,
            ),
          ),
        );
    }
  }

  Widget _walletBox(BuildContext context) {
    final shownBalance = walletBalanceHTG ?? 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1020),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: stroke),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final addMoneyButton = _AnimatedAddMoneyButton(
            onPressed: () => _openAddMoney(context),
            label: "Ajoutez de l'argent",
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet_rounded,
                    color: moncashOrange,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'HTG ${shownBalance.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<WalletMonitorSummary>(
                valueListenable: ServiceMenuScreen.walletMonitorSummary,
                builder: (context, summary, _) {
                  return _walletMonitorStrip(summary);
                },
              ),
              const SizedBox(height: 8),
              Center(child: addMoneyButton),
              const SizedBox(height: 6),
              Text(
                'Rechargez votre portefeuille via MonCash, NatCash, Stripe, Apple Pay ou PayPal.',
                style: TextStyle(
                  color: muted.withValues(alpha: 0.95),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _walletMonitorStrip(WalletMonitorSummary summary) {
    final hasRows = summary.count > 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: moncashOrange.withValues(alpha: 0.35)),
      ),
      child: hasRows
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.receipt_long_rounded,
                      color: moncashOrange,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Wallet records: ${summary.count} • Sales ${summary.salesHtg.toStringAsFixed(0)} HTG • Fees ${summary.feesHtg.toStringAsFixed(0)} HTG',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (summary.lastReference.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${summary.lastMethod} • ${summary.lastReference} • ${summary.lastAmountHtg.toStringAsFixed(0)} HTG',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: muted.withValues(alpha: 0.95),
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            )
          : Row(
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: moncashOrange,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Wallet monitor ready: MonCash/Natcash receipts appear here.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: muted.withValues(alpha: 0.95),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _openServiceFinder(
    BuildContext context,
    List<_ServiceItem> services,
  ) async {
    final searchController = TextEditingController();
    var query = '';

    final picked = await showModalBottomSheet<_ServiceItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: card,
      barrierColor: Colors.black.withValues(alpha: 0.66),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (stateContext, setState) {
            final q = query.trim().toLowerCase();
            final filtered = q.isEmpty
                ? services
                : services.where((service) {
                    final blob = '${service.name} ${service.serviceKey}'
                        .toLowerCase();
                    return blob.contains(q);
                  }).toList();

            return SafeArea(
              // The sheet can grow to full height; keep its header below the
              // iPhone status area/Dynamic Island so the return button stays
              // visible and tappable.
              top: true,
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  12,
                  14,
                  16 + MediaQuery.of(sheetContext).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.arrow_back_rounded),
                          color: ink,
                          tooltip: 'Return to services',
                        ),
                        const Expanded(
                          child: Text(
                            'Recherche rapide',
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: searchController,
                      onChanged: (value) => setState(() => query = value),
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Tapez un service...',
                        hintStyle: const TextStyle(
                          color: muted,
                          fontWeight: FontWeight.w700,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: moncashOrange,
                        ),
                        filled: true,
                        fillColor: const Color(0xFF0A1020),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: stroke),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: moncashOrange,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'Aucun service trouvé.',
                          style: TextStyle(
                            color: muted.withValues(alpha: 0.95),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (ctx, index) {
                            final service = filtered[index];
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => Navigator.pop(sheetContext, service),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A1020),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: service.enabled
                                        ? moncashOrange.withValues(alpha: 0.6)
                                        : comingSoon.withValues(alpha: 0.7),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 17,
                                      backgroundColor: service.color.withValues(
                                        alpha: 0.18,
                                      ),
                                      child: service.assetPath == null
                                          ? Icon(
                                              service.icon,
                                              size: 18,
                                              color: service.color,
                                            )
                                          : ClipOval(
                                              child: Image.asset(
                                                service.assetPath!,
                                                width: 26,
                                                height: 26,
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) => Icon(
                                                      service.icon,
                                                      size: 18,
                                                      color: service.color,
                                                    ),
                                              ),
                                            ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        service.name,
                                        style: const TextStyle(
                                          color: ink,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: service.enabled
                                              ? const Color(0xFF16A34A)
                                              : comingSoon,
                                        ),
                                        color: service.enabled
                                            ? const Color(0x1A16A34A)
                                            : comingSoon.withValues(
                                                alpha: 0.95,
                                              ),
                                      ),
                                      child: Text(
                                        service.enabled ? 'ACTIF' : 'BIENTÔT',
                                        style: TextStyle(
                                          color: service.enabled
                                              ? const Color(0xFF86EFAC)
                                              : const Color(0xFF111827),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                          letterSpacing: 0.25,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    // The modal future completes as its reverse animation starts. Disposing
    // immediately leaves the still-rendering TextField with a dead
    // controller, which triggers a widget exception and layout cascade.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    searchController.dispose();

    if (!context.mounted || picked == null) return;
    if (!picked.enabled) {
      _showSnack(context, '${picked.name} bientôt disponible.');
      return;
    }
    await _openService(context, picked.name);
  }

  @override
  Widget build(BuildContext context) {
    // The H10 is 720 physical pixels wide (360dp). Keeping the account name
    // and five action icons in its app bar creates a RenderFlex overflow.
    // Preserve the primary search action and place the secondary actions in a
    // compact overflow menu on POS-sized displays.
    final compactPosLayout = MediaQuery.sizeOf(context).width < 600;
    final services = <_ServiceItem>[
      _ServiceItem(
        serviceKey: 'moncash',
        name: 'Moncash',
        icon: Icons.account_balance_wallet,
        color: moncashOrange,
        assetPath: 'assets/moncash.png',
        enabled: _isServiceEnabled('moncash'),
      ),
      _ServiceItem(
        serviceKey: 'carnetplus',
        name: 'Carnet+',
        icon: Icons.menu_book_rounded,
        color: const Color(0xFF34D399),
        enabled: _isServiceEnabled('carnetplus'),
      ),
      _ServiceItem(
        serviceKey: 'kanbizz',
        name: 'Kanbizz',
        icon: Icons.groups_rounded,
        color: const Color(0xFF4F46E5),
        enabled: _isServiceEnabled('kanbizz'),
      ),
      _ServiceItem(
        serviceKey: 'sol_dijital',
        name: 'Sol Dijital',
        icon: Icons.savings_rounded,
        color: const Color(0xFF0EA5A4),
        enabled: _isServiceEnabled('kanbizz'),
      ),
      _ServiceItem(
        serviceKey: 'natcash',
        name: 'Natcash',
        icon: Icons.payments_outlined,
        color: moncashOrange,
        assetPath: 'assets/natcom.png',
        enabled: _isServiceEnabled('natcash'),
      ),
      _ServiceItem(
        serviceKey: 'topup',
        name: 'Topup',
        icon: Icons.phone_android_rounded,
        color: moncashOrange,
        assetPath: 'assets/topup.jpeg',
        enabled: _isServiceEnabled('topup'),
      ),
      _ServiceItem(
        serviceKey: 'sezapay',
        name: 'SezaPay',
        icon: Icons.account_balance_wallet,
        color: Colors.amber,
        assetPath: 'assets/seza_logo.png',
        enabled: _isServiceEnabled('sezapay'),
      ),
      _ServiceItem(
        serviceKey: 'crypto',
        name: 'Tolocrypto',
        icon: Icons.currency_bitcoin_rounded,
        color: const Color(0xFFF59E0B),
        enabled: _isServiceEnabled('crypto'),
      ),
      _ServiceItem(
        serviceKey: 'boutik',
        name: 'Seza Boutik',
        icon: Icons.point_of_sale_rounded,
        color: const Color(0xFF22C55E),
        enabled: _isServiceEnabled('boutik'),
      ),
      _ServiceItem(
        serviceKey: 'wooliber',
        name: 'Wooliber',
        icon: Icons.local_taxi_rounded,
        color: const Color(0xFF14B8A6),
        enabled: _isServiceEnabled('wooliber'),
      ),
      _ServiceItem(
        serviceKey: 'transfert',
        name: 'Ria Transfert',
        icon: Icons.swap_horiz_rounded,
        color: moncashOrange,
        assetPath:
            'assets/3f2aaef6-e72a-486f-9bbe-e85a91286914_Authorized-Agent_M_Image.jpg',
        enabled: _isServiceEnabled('transfert'),
      ),
      _ServiceItem(
        serviceKey: 'flight',
        name: 'Flight Tracker',
        icon: Icons.flight_takeoff_rounded,
        color: const Color(0xFF60A5FA),
        enabled: _isServiceEnabled('flight'),
      ),
      _ServiceItem(
        serviceKey: 'esim',
        name: 'Seza eSIM',
        icon: Icons.sim_card_rounded,
        color: moncashOrange,
        assetPath: 'assets/esim.png',
        enabled: _isServiceEnabled('esim'),
      ),
      const _ServiceItem(
        serviceKey: 'examify',
        name: 'Examify',
        icon: Icons.fact_check_rounded,
        color: Color(0xFF38BDF8),
        enabled: true,
      ),
      _ServiceItem(
        serviceKey: 'sogebank',
        name: 'Sogebank',
        icon: Icons.account_balance_rounded,
        color: moncashOrange,
        assetPath: 'assets/sogebank.jpg',
        enabled: _isServiceEnabled('sogebank'),
      ),
      _ServiceItem(
        serviceKey: 'unibank',
        name: 'Unibank',
        icon: Icons.domain_rounded,
        color: moncashOrange,
        assetPath: 'assets/unibank.jpeg',
        enabled: _isServiceEnabled('unibank'),
      ),
    ];

    return _WalletTransactionMonitorBridge(
      resellerId: resellerId,
      agentName: agentName,
      accessCode: accessCode,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          title: Text(
            compactPosLayout
                ? (agentName.isEmpty ? resellerId : agentName)
                : 'Services',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: moncashOrange,
              fontWeight: FontWeight.w900,
            ),
          ),
          actions: [
            if (!compactPosLayout)
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Center(
                  child: Text(
                    agentName.isEmpty ? resellerId : agentName,
                    style: const TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Recherche rapide',
              onPressed: () => _openServiceFinder(context, services),
              icon: const Icon(Icons.search_rounded),
            ),
            if (compactPosLayout)
              PopupMenuButton<String>(
                tooltip: 'Plus d’actions',
                onSelected: (action) {
                  switch (action) {
                    case 'profile':
                      _openProfile(context);
                      break;
                    case 'admin':
                      openProtectedSezaOsAdmin(context);
                      break;
                    case 'logout':
                      _logout(context);
                      break;
                  }
                },
                itemBuilder: (menuContext) => const [
                  PopupMenuItem(
                    value: 'profile',
                    child: ListTile(
                      leading: Icon(Icons.person_add_alt_1_rounded),
                      title: Text('Modifier profil'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'admin',
                    child: ListTile(
                      leading: Icon(Icons.admin_panel_settings_outlined),
                      title: Text('SezaOS Admin'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'logout',
                    child: ListTile(
                      leading: Icon(Icons.logout_rounded),
                      title: Text('Déconnexion'),
                    ),
                  ),
                ],
              )
            else ...[
              IconButton(
                tooltip: 'Modifier profil',
                onPressed: () => _openProfile(context),
                icon: const Icon(Icons.person_add_alt_1_rounded),
              ),
              _serviceAiActionButton(
                context,
                serviceKey: 'services',
                resellerId: resellerId,
              ),
              IconButton(
                tooltip: 'SezaOS Admin',
                onPressed: () => openProtectedSezaOsAdmin(context),
                icon: const Icon(Icons.admin_panel_settings_outlined),
              ),
              IconButton(
                tooltip: 'Déconnexion',
                onPressed: () => _logout(context),
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: Column(
            children: [
              _walletBox(context),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  itemCount: services.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.18,
                  ),
                  itemBuilder: (context, index) {
                    final service = services[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        if (!service.enabled) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${service.name} bientôt disponible.',
                              ),
                            ),
                          );
                          return;
                        }
                        await _openService(context, service.name);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: service.enabled
                              ? card
                              : card.withValues(alpha: 0.70),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: service.enabled
                                ? moncashOrange.withValues(alpha: 0.55)
                                : comingSoon.withValues(alpha: 0.7),
                            width: 1.6,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x29000000),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CircleAvatar(
                              radius: 23,
                              backgroundColor: service.color.withValues(
                                alpha: 0.22,
                              ),
                              child: service.assetPath == null
                                  ? Icon(service.icon, color: service.color)
                                  : ClipOval(
                                      child: Image.asset(
                                        service.assetPath!,
                                        width: 34,
                                        height: 34,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Icon(
                                                  service.icon,
                                                  color: service.color,
                                                ),
                                      ),
                                    ),
                            ),
                            Text(
                              service.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: service.enabled ? moncashOrange : muted,
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: service.enabled
                                      ? const Color(0xFF16A34A)
                                      : comingSoon,
                                ),
                                color: service.enabled
                                    ? const Color(0x1A16A34A)
                                    : comingSoon.withValues(alpha: 0.95),
                              ),
                              child: Text(
                                service.enabled ? 'ACTIF' : 'BIENTÔT',
                                style: TextStyle(
                                  color: service.enabled
                                      ? const Color(0xFF86EFAC)
                                      : const Color(0xFF111827),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                  letterSpacing: 0.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletTransactionMonitorBridge extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String accessCode;
  final Widget child;

  const _WalletTransactionMonitorBridge({
    required this.resellerId,
    required this.agentName,
    required this.accessCode,
    required this.child,
  });

  @override
  State<_WalletTransactionMonitorBridge> createState() =>
      _WalletTransactionMonitorBridgeState();
}

class _WalletTransactionMonitorBridgeState
    extends State<_WalletTransactionMonitorBridge>
    with WidgetsBindingObserver {
  static const double _feeRate = 0.02;
  final String _apiBase = SezaBackendConfig.apiBase;
  final Set<String> _handledKeys = <String>{};
  StreamSubscription<WalletNotificationEvent>? _sub;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sub = ExternalWalletAppLauncher.notificationEvents.listen(_handleEvent);
    unawaited(_pollPending());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_pollPending());
    }
  }

  Future<void> _pollPending() async {
    final events = await ExternalWalletAppLauncher.pendingNotifications();
    if (!mounted || events.isEmpty) return;
    await ExternalWalletAppLauncher.clearPendingNotifications();
    for (final event in events) {
      if (!mounted) return;
      await _handleEvent(event);
    }
  }

  Future<void> _handleEvent(WalletNotificationEvent event) async {
    if (_busy || !mounted) return;
    final key = '${event.wallet.name}|${event.raw}|${event.detectedAt.minute}';
    if (!_handledKeys.add(key)) return;
    final label = ExternalWalletAppLauncher.walletLabel(event.wallet);
    final amount = _extractAmount(event.raw);
    final reference = _extractReference(event.raw);
    await _confirmAndPrint(
      wallet: event.wallet,
      label: label,
      amountHint: amount == null ? '' : amount.toStringAsFixed(0),
      referenceHint: reference,
      notesHint: event.raw,
    );
  }

  Future<void> _confirmAndPrint({
    required ExternalWalletApp wallet,
    required String label,
    required String amountHint,
    required String referenceHint,
    required String notesHint,
  }) async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    _busy = true;
    final amountController = TextEditingController(text: amountHint);
    final phoneController = TextEditingController();
    final refController = TextEditingController(text: referenceHint);
    final notesController = TextEditingController(text: notesHint);
    try {
      final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text('Confirm $label Transaction'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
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
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Customer phone',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Reference ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesController,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Detected notification',
                    border: OutlineInputBorder(),
                  ),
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
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save & Print'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      final amount = double.tryParse(
        amountController.text.trim().replaceAll(',', '.'),
      );
      final reference = refController.text.trim();
      if (amount == null || amount <= 0 || reference.isEmpty) {
        _snack('Amount and reference are required.');
        return;
      }
      await _saveAndPrint(
        wallet: wallet,
        label: label,
        amount: amount,
        phone: phoneController.text.trim(),
        reference: reference,
        notes: notesController.text.trim(),
      );
    } finally {
      amountController.dispose();
      phoneController.dispose();
      refController.dispose();
      notesController.dispose();
      _busy = false;
    }
  }

  Future<void> _saveAndPrint({
    required ExternalWalletApp wallet,
    required String label,
    required double amount,
    required String phone,
    required String reference,
    required String notes,
  }) async {
    final fee = amount * _feeRate;
    final total = amount + fee;
    final method = ExternalWalletAppLauncher.walletKey(wallet);
    final payload = jsonEncode({
      'resellerId': widget.resellerId,
      'agentName': widget.agentName,
      'paymentMethod': method,
      'amountHTG': amount,
      'customerPhone': phone,
      'referenceId': reference,
      'transactionType': 'external_payment',
      'saleType': 'external_payment',
      'notes': notes,
      'platformFeeHTG': fee,
      'totalChargedHTG': total,
      'feeRate': _feeRate,
      'source': 'wallet_notification_monitor',
    });
    final endpoints = <String>[
      '/api/pos/external-payments/record',
      '/api/reseller/external-payments',
      '/api/ledger/external-payment',
    ];

    Map<String, dynamic>? data;
    String? lastErr;
    for (final ep in endpoints) {
      final resp = await http
          .post(
            Uri.parse('$_apiBase$ep'),
            headers: const {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 20));
      final decoded = _decodeJson(resp.body);
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          decoded['ok'] != false) {
        data = decoded;
        break;
      }
      lastErr = (decoded['error'] ?? 'HTTP ${resp.statusCode} on $ep')
          .toString();
    }
    if (data == null) {
      _snack(lastErr ?? 'Transaction was not saved.');
      return;
    }

    final txnId = (data['txnId'] ?? data['id'] ?? reference).toString();
    final receipt = SezaReceipt(
      businessName: label,
      accountLabel: 'Compte-Entreprise',
      createdAt: DateTime.now(),
      agentName: widget.agentName,
      resellerId: widget.resellerId,
      accessCode: widget.accessCode,
      msisdn: phone.replaceAll(RegExp(r'\D'), ''),
      operatorName: '$label Payment',
      clientAmountHTG: amount,
      sentAmountHTG: total,
      receivedAmountHTG: amount,
      txnId: txnId,
      status: 'SUCCESS',
    );
    final printed = await SezaThermalPrinter.printReceipt(receipt);
    ServiceMenuScreen.walletMonitorSummary.value = ServiceMenuScreen
        .walletMonitorSummary
        .value
        .add(
          method: label,
          amountHtg: amount,
          feeHtg: fee,
          reference: reference,
        );
    _snack(
      printed
          ? '$label receipt printed.'
          : '$label transaction saved. Printer not connected.',
    );
  }

  Map<String, dynamic> _decodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {}
    return const <String, dynamic>{};
  }

  double? _extractAmount(String raw) {
    final match = RegExp(
      r'([0-9]+(?:[,.][0-9]{1,2})?)\s*(?:HTG|GDES|GOURDES?)',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match == null) return null;
    return double.tryParse(match.group(1)!.replaceAll(',', '.'));
  }

  String _extractReference(String raw) {
    final patterns = <RegExp>[
      RegExp(
        r'(?:ref(?:erence)?|id|transaction)\s*[:#-]?\s*([A-Z0-9-]{5,})',
        caseSensitive: false,
      ),
      RegExp(r'\b([A-Z0-9]{6,})\b'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(raw.toUpperCase());
      if (match != null) return match.group(1) ?? '';
    }
    return '';
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _AnimatedAddMoneyButton extends StatefulWidget {
  final VoidCallback onPressed;
  final String label;

  const _AnimatedAddMoneyButton({required this.onPressed, required this.label});

  @override
  State<_AnimatedAddMoneyButton> createState() =>
      _AnimatedAddMoneyButtonState();
}

class _AnimatedAddMoneyButtonState extends State<_AnimatedAddMoneyButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _glow;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: 1.0,
      end: 1.06,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _glow = Tween<double>(
      begin: 0.35,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: AnimatedBuilder(
        animation: _controller,
        child: Material(
          color: const Color(0x1AF97316),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: widget.onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.add_circle_outline_rounded,
                    color: ServiceMenuScreen.moncashOrange,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: ServiceMenuScreen.ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        builder: (context, child) {
          final glow = _glow.value;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: ServiceMenuScreen.moncashOrange.withValues(
                  alpha: 0.5 + (0.35 * glow),
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: ServiceMenuScreen.moncashOrange.withValues(
                    alpha: 0.10 + (0.22 * glow),
                  ),
                  blurRadius: 10 + (10 * glow),
                  spreadRadius: 0.5 + (0.6 * glow),
                ),
              ],
            ),
            child: child,
          );
        },
      ),
    );
  }
}

class _ServiceItem {
  final String serviceKey;
  final String name;
  final IconData icon;
  final Color color;
  final String? assetPath;
  final bool enabled;

  const _ServiceItem({
    required this.serviceKey,
    required this.name,
    required this.icon,
    required this.color,
    this.assetPath,
    required this.enabled,
  });
}

class WalletMonitorSummary {
  final int count;
  final double salesHtg;
  final double feesHtg;
  final String lastMethod;
  final String lastReference;
  final double lastAmountHtg;

  const WalletMonitorSummary({
    this.count = 0,
    this.salesHtg = 0,
    this.feesHtg = 0,
    this.lastMethod = '',
    this.lastReference = '',
    this.lastAmountHtg = 0,
  });

  WalletMonitorSummary add({
    required String method,
    required double amountHtg,
    required double feeHtg,
    required String reference,
  }) {
    return WalletMonitorSummary(
      count: count + 1,
      salesHtg: salesHtg + amountHtg,
      feesHtg: feesHtg + feeHtg,
      lastMethod: method,
      lastReference: reference,
      lastAmountHtg: amountHtg,
    );
  }
}

enum _AddMoneyGateway {
  h10MockTopup,
  moncash,
  natcash,
  stripe,
  applePay,
  paypal,
}

enum _MonCashAddMoneyAction { openApp, manualCashout }

class ExternalWalletServiceScreen extends StatefulWidget {
  final ExternalWalletApp wallet;
  final String resellerId;
  final String agentName;
  final String accessCode;

  const ExternalWalletServiceScreen({
    super.key,
    required this.wallet,
    required this.resellerId,
    required this.agentName,
    required this.accessCode,
  });

  @override
  State<ExternalWalletServiceScreen> createState() =>
      _ExternalWalletServiceScreenState();
}

class _ExternalWalletServiceScreenState
    extends State<ExternalWalletServiceScreen> {
  static const double _feeRate = 0.02;
  final String _apiBase = SezaBackendConfig.apiBase;

  bool _recording = false;
  bool _monitorEnabled = false;
  StreamSubscription<WalletNotificationEvent>? _monitorSub;
  final List<Map<String, dynamic>> _history = [];

  String get _label => ExternalWalletAppLauncher.walletLabel(widget.wallet);
  String get _method => ExternalWalletAppLauncher.walletKey(widget.wallet);
  double get _salesTotal => _history.fold<double>(
    0,
    (sum, row) => sum + ((row['amount'] as num?)?.toDouble() ?? 0),
  );
  double get _feeTotal => _history.fold<double>(
    0,
    (sum, row) => sum + ((row['fee'] as num?)?.toDouble() ?? 0),
  );

  @override
  void initState() {
    super.initState();
    _initMonitor();
  }

  @override
  void dispose() {
    _monitorSub?.cancel();
    super.dispose();
  }

  Future<void> _initMonitor() async {
    final enabled =
        await ExternalWalletAppLauncher.hasNotificationMonitorPermission();
    if (!mounted) return;
    setState(() => _monitorEnabled = enabled);
    _monitorSub = ExternalWalletAppLauncher.notificationEvents.listen((event) {
      if (event.wallet != widget.wallet) return;
      _handleDetectedTransaction(event);
    });
  }

  Future<void> _enableMonitor() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      _snack('Wallet monitoring is available on Android POS.');
      return;
    }
    final enabled =
        await ExternalWalletAppLauncher.hasNotificationMonitorPermission();
    if (enabled) {
      if (mounted) setState(() => _monitorEnabled = true);
      _snack('$_label transaction monitor is active.');
      return;
    }
    await ExternalWalletAppLauncher.requestNotificationMonitorPermission();
    if (!mounted) return;
    _snack('Enable Seza wallet transaction monitor, then return to Seza.');
  }

  Future<void> _handleDetectedTransaction(WalletNotificationEvent event) async {
    if (!mounted || _recording) return;
    final amount = _extractAmount(event.raw);
    final reference = _extractReference(event.raw);
    await _recordPayment(
      amountHint: amount == null ? '' : amount.toStringAsFixed(0),
      referenceHint: reference,
      notesHint: event.raw,
    );
  }

  Future<void> _pay() async {
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    if (defaultTargetPlatform != TargetPlatform.android) {
      _snack('$_label payments are available on Android POS.');
      return;
    }
    try {
      final installed = await ExternalWalletAppLauncher.isInstalled(
        widget.wallet,
      );
      if (!mounted) return;
      if (!installed) {
        _snack('Set up $_label payments on this device first.');
        return;
      }
      final opened = await ExternalWalletAppLauncher.launch(widget.wallet);
      if (!mounted) return;
      if (!opened) {
        _snack('$_label payments are not ready on this device.');
        return;
      }
      _snack('Complete the $_label payment, then return to Seza to record.');
    } on PlatformException {
      if (!mounted) return;
      _snack('$_label payments are not ready on this device.');
    }
  }

  Future<void> _recordPayment({
    String amountHint = '500',
    String phoneHint = '50936123456',
    String referenceHint = 'TEST12345',
    String notesHint = 'Test receipt',
  }) async {
    if (_recording) return;
    if (!await requireSezaOsPaymentReady(context)) return;
    if (!mounted) return;
    final amountController = TextEditingController(text: amountHint);
    final phoneController = TextEditingController(text: phoneHint);
    final refController = TextEditingController(text: referenceHint);
    final notesController = TextEditingController(text: notesHint);
    var txType = 'external_payment';

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFF8FAFC),
          title: Text('Confirm $_label Transaction'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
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
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Customer phone',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Reference ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: txType,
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
                    setDialogState(() => txType = value);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesController,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notes',
                    border: OutlineInputBorder(),
                  ),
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
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Record & Print'),
            ),
          ],
        ),
      ),
    );

    final amount = double.tryParse(
      amountController.text.trim().replaceAll(',', '.'),
    );
    final phone = phoneController.text.trim();
    final reference = refController.text.trim();
    final notes = notesController.text.trim();
    amountController.dispose();
    phoneController.dispose();
    refController.dispose();
    notesController.dispose();

    if (ok != true) return;
    if (amount == null || amount <= 0 || reference.isEmpty) {
      _snack('Amount and reference are required.');
      return;
    }

    await _saveAndPrint(
      amount: amount,
      phone: phone,
      reference: reference,
      txType: txType,
      notes: notes,
    );
  }

  Future<void> _saveAndPrint({
    required double amount,
    required String phone,
    required String reference,
    required String txType,
    required String notes,
  }) async {
    setState(() => _recording = true);
    final fee = amount * _feeRate;
    final total = amount + fee;
    final payload = jsonEncode({
      'resellerId': widget.resellerId,
      'agentName': widget.agentName,
      'paymentMethod': _method,
      'amountHTG': amount,
      'customerPhone': phone,
      'referenceId': reference,
      'transactionType': txType,
      'saleType': txType,
      'notes': notes,
      'platformFeeHTG': fee,
      'totalChargedHTG': total,
      'feeRate': _feeRate,
      'source': 'service_${_method}_record',
    });
    final endpoints = <String>[
      '/api/pos/external-payments/record',
      '/api/reseller/external-payments',
      '/api/ledger/external-payment',
    ];

    Map<String, dynamic>? data;
    String? lastErr;
    try {
      for (final ep in endpoints) {
        final resp = await http
            .post(
              Uri.parse('$_apiBase$ep'),
              headers: const {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(const Duration(seconds: 20));
        final decoded = _decodeJson(resp.body);
        if (resp.statusCode >= 200 &&
            resp.statusCode < 300 &&
            decoded['ok'] != false) {
          data = decoded;
          break;
        }
        lastErr = (decoded['error'] ?? 'HTTP ${resp.statusCode} on $ep')
            .toString();
      }

      if (data == null) {
        _snack(lastErr ?? 'Payment was not recorded.');
        return;
      }

      final txnId = (data['txnId'] ?? data['id'] ?? reference).toString();
      final now = DateTime.now();
      final receipt = SezaReceipt(
        businessName: _label,
        accountLabel: 'Compte-Entreprise',
        createdAt: now,
        agentName: widget.agentName,
        resellerId: widget.resellerId,
        accessCode: widget.accessCode,
        msisdn: phone.replaceAll(RegExp(r'\D'), ''),
        operatorName: '$_label Payment',
        clientAmountHTG: amount,
        sentAmountHTG: total,
        receivedAmountHTG: amount,
        txnId: txnId,
        status: 'SUCCESS',
      );
      final printed = await SezaThermalPrinter.printReceipt(receipt);
      if (!mounted) return;
      setState(() {
        _history.insert(0, {
          'txnId': txnId,
          'amount': amount,
          'fee': fee,
          'total': total,
          'phone': phone,
          'reference': reference,
          'createdAt': now,
          'printed': printed,
        });
      });
      _snack(
        printed
            ? '$_label payment recorded and receipt printed.'
            : '$_label payment recorded. Printer not connected.',
      );
    } on TimeoutException {
      _snack('Timeout recording $_label payment.');
    } catch (_) {
      _snack('Network error recording $_label payment.');
    } finally {
      if (mounted) setState(() => _recording = false);
    }
  }

  Map<String, dynamic> _decodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {}
    return const <String, dynamic>{};
  }

  double? _extractAmount(String raw) {
    final match = RegExp(
      r'([0-9]+(?:[,.][0-9]{1,2})?)\s*(?:HTG|GDES|GOURDES?)',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match == null) return null;
    return double.tryParse(match.group(1)!.replaceAll(',', '.'));
  }

  String _extractReference(String raw) {
    final patterns = <RegExp>[
      RegExp(
        r'(?:ref(?:erence)?|id|transaction)\s*[:#-]?\s*([A-Z0-9-]{5,})',
        caseSensitive: false,
      ),
      RegExp(r'\b([A-Z0-9]{6,})\b'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(raw.toUpperCase());
      if (match != null) return match.group(1) ?? '';
    }
    return '';
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServiceMenuScreen.bg,
      appBar: AppBar(
        backgroundColor: ServiceMenuScreen.bg,
        foregroundColor: ServiceMenuScreen.ink,
        title: Text('$_label Service'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _serviceAssistantSection(
            context,
            serviceKey: _method,
            resellerId: widget.resellerId,
            accentColor: ServiceMenuScreen.moncashOrange,
          ),
          const SizedBox(height: 14),
          _panel(
            children: [
              Text(
                '$_label POS Rail',
                style: const TextStyle(
                  color: ServiceMenuScreen.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Accept customer payment, record the wallet reference, print the Seza receipt, and monitor fee revenue.',
                style: TextStyle(
                  color: ServiceMenuScreen.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _pay,
                icon: const Icon(Icons.payments_rounded),
                label: Text('Pay with $_label'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _enableMonitor,
                icon: Icon(
                  _monitorEnabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                ),
                label: Text(
                  _monitorEnabled
                      ? 'Transaction Monitor Active'
                      : 'Enable Transaction Monitor',
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _recording ? null : () => _recordPayment(),
                icon: const Icon(Icons.receipt_long_rounded),
                label: Text(
                  _recording ? 'Recording...' : 'Manual Record & Print',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _metricTile(
                  'Sales',
                  '${_salesTotal.toStringAsFixed(0)} HTG',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricTile(
                  'Fees',
                  '${_feeTotal.toStringAsFixed(0)} HTG',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _metricTile('Txns', '${_history.length}')),
            ],
          ),
          const SizedBox(height: 14),
          _panel(
            children: [
              const Text(
                'Service History',
                style: TextStyle(
                  color: ServiceMenuScreen.ink,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              if (_history.isEmpty)
                const Text(
                  'No recorded payments yet.',
                  style: TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                ..._history.map(
                  (row) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${row['reference']} • ${row['amount'].toStringAsFixed(0)} HTG',
                      style: const TextStyle(
                        color: ServiceMenuScreen.ink,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    subtitle: Text(
                      'Fee ${row['fee'].toStringAsFixed(0)} HTG • ${row['printed'] == true ? 'Printed' : 'Saved'}',
                      style: const TextStyle(color: ServiceMenuScreen.muted),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _panel({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _metricTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: ServiceMenuScreen.muted,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ServiceMenuScreen.ink,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class ServicePlaceholderScreen extends StatelessWidget {
  final String serviceName;
  final String? message;
  final String? serviceKey;
  final String? resellerId;

  const ServicePlaceholderScreen({
    super.key,
    required this.serviceName,
    this.message,
    this.serviceKey,
    this.resellerId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      appBar: AppBar(
        backgroundColor: const Color(0xFF020617),
        title: Text(serviceName),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (serviceKey != null) ...[
                _serviceAssistantSection(
                  context,
                  serviceKey: serviceKey!,
                  resellerId: resellerId ?? '',
                  accentColor: ServiceMenuScreen.moncashOrange,
                ),
                const SizedBox(height: 16),
              ],
              Text(
                message ?? 'La page $serviceName est prête à être connectée.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFE5E7EB),
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
