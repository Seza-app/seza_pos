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
  static const String _apiBase = 'https://api.seza.cash';
  static const List<String> _moncashRequestEndpoints = <String>[
    '/api/reseller/wallet/moncash-request',
    '/api/pos/wallet/moncash-request',
    '/api/pos/moncash/request',
    '/api/moncash-request',
  ];

  bool _isServiceEnabled(String key) {
    if (serviceAccess.containsKey(key)) return serviceAccess[key] == true;
    if (key == 'transfert') return canTransfer;
    return true;
  }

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
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  void _openMoncashWallet(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MoncashPosScreen(resellerId: resellerId, agentName: agentName),
      ),
    );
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

  String? _normalizeMoncashPhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length == 8) digits = '509$digits';
    if (digits.length != 11 || !digits.startsWith('509')) return null;
    return digits;
  }

  Map<String, dynamic> _decodeJsonBody(String body) {
    if (body.trim().isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
      return <String, dynamic>{'raw': decoded.toString()};
    } catch (_) {
      return <String, dynamic>{'raw': body};
    }
  }

  String _extractMoncashError(
    Map<String, dynamic> data,
    int statusCode,
    String endpoint,
  ) {
    final msg = (data['error'] ?? data['message'] ?? '').toString().trim();
    if (msg.isNotEmpty) return msg;
    return 'HTTP $statusCode sur $endpoint';
  }

  Future<_MoncashGatewayRequestInput?> _askMoncashGatewayInput(
    BuildContext context,
  ) async {
    final amountController = TextEditingController();
    final phoneController = TextEditingController();
    String? inlineError;

    final result = await showDialog<_MoncashGatewayRequestInput>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (stateContext, setState) {
            return AlertDialog(
              title: const Text('Passerelle MonCash'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Montant HTG',
                      hintText: 'ex: 500',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone MonCash (optionnel)',
                      hintText: '509XXXXXXXX',
                    ),
                  ),
                  if (inlineError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      inlineError!,
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final amountRaw = amountController.text
                        .replaceAll(RegExp(r'[^0-9.,]'), '')
                        .replaceAll(',', '.')
                        .trim();
                    final amount = double.tryParse(amountRaw);
                    final phone = _normalizeMoncashPhone(phoneController.text);

                    if (amount == null || amount < 100) {
                      setState(() => inlineError = 'Montant minimum: 100 HTG.');
                      return;
                    }
                    if (phone == null) {
                      setState(
                        () => inlineError =
                            'Numéro invalide. Utilisez 509XXXXXXXX ou vide.',
                      );
                      return;
                    }

                    Navigator.pop(
                      dialogContext,
                      _MoncashGatewayRequestInput(
                        amountHtg: amount,
                        moncashPhone: phone,
                      ),
                    );
                  },
                  child: const Text('Ouvrir la passerelle'),
                ),
              ],
            );
          },
        );
      },
    );

    amountController.dispose();
    phoneController.dispose();
    return result;
  }

  Future<void> _openMoncashGateway(BuildContext context) async {
    final input = await _askMoncashGatewayInput(context);
    if (input == null || !context.mounted) return;

    final payload = jsonEncode({
      'amountHTG': input.amountHtg,
      'moncashPhone': input.moncashPhone,
      'agentName': agentName,
      'resellerId': resellerId,
    });

    String? redirectUrl;
    String? reference;
    String? lastError;

    for (final endpoint in _moncashRequestEndpoints) {
      try {
        final uri = Uri.parse('$_apiBase$endpoint');
        final response = await http
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(const Duration(seconds: 25));

        final data = _decodeJsonBody(response.body);
        final currentUrl = (data['redirectUrl'] ?? '').toString().trim();

        if (response.statusCode == 200 &&
            data['ok'] == true &&
            currentUrl.isNotEmpty) {
          redirectUrl = currentUrl;
          reference = (data['reference'] ?? '').toString().trim();
          break;
        }

        lastError = _extractMoncashError(data, response.statusCode, endpoint);
      } on TimeoutException {
        lastError = 'Timeout MonCash sur $endpoint.';
      } catch (_) {
        lastError = 'Erreur réseau MonCash sur $endpoint.';
      }
    }

    if (!context.mounted) return;
    if (redirectUrl == null) {
      _showSnack(
        context,
        lastError ?? 'La création du paiement MonCash a échoué.',
      );
      return;
    }

    final link = Uri.tryParse(redirectUrl);
    if (link == null) {
      _showSnack(context, 'redirectUrl MonCash invalide.');
      return;
    }

    final opened = await launchUrl(link, mode: LaunchMode.externalApplication);
    if (!context.mounted) return;
    if (!opened) {
      _showSnack(context, 'Impossible d’ouvrir MonCash automatiquement.');
      return;
    }

    _showSnack(
      context,
      reference == null || reference.isEmpty
          ? 'Passerelle MonCash ouverte.'
          : 'Passerelle MonCash ouverte. Réf: $reference',
    );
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
        await _openMoncashGateway(context);
        break;
      case _AddMoneyGateway.natcash:
        _openGatewayPlaceholder(
          context,
          'NatCash',
          message: 'NatCash sera disponible bientôt.',
        );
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
    }
  }

  Future<void> _openAddMoney(BuildContext context) async {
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
                  option(
                    _AddMoneyGateway.moncash,
                    title: 'MonCash',
                    subtitle: 'Passerelle MonCash',
                    icon: Icons.account_balance_wallet_rounded,
                    color: moncashOrange,
                    assetPath: 'assets/moncash.png',
                  ),
                  const SizedBox(height: 8),
                  option(
                    _AddMoneyGateway.natcash,
                    title: 'NatCash',
                    subtitle: 'Bientôt disponible',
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

  void _openService(BuildContext context, String serviceName) {
    switch (serviceName) {
      case 'Seza Talk':
      case 'XSeza AI':
        unawaited(
          _openSezaServiceAiSheet(
            context,
            serviceKey: 'services',
            resellerId: resellerId,
          ),
        );
        break;
      case 'Moncash':
        _openMoncashWallet(context);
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
      case 'Natcash':
        _openGatewayPlaceholder(
          context,
          'NatCash',
          serviceKey: 'natcash',
          message:
              'NatCash sera disponible bientôt pour la recharge wallet depuis ce module.',
        );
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
                  'https://api.seza.cash/pos_transfer.html?resellerId=${Uri.encodeComponent(accessCode.isNotEmpty ? accessCode : resellerId)}&agentName=${Uri.encodeComponent(agentName)}&service=${Uri.encodeComponent('Ria Cash Pickup')}',
              title: 'Ria Money Transfert',
              resellerId: resellerId,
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

  Future<void> _openServiceFinder(
    BuildContext context,
    List<_ServiceItem> services,
  ) async {
    final searchController = TextEditingController();
    var query = '';

    final picked = await showModalBottomSheet<_ServiceItem>(
      context: context,
      isScrollControlled: true,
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
              top: false,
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
                    const Text(
                      'Recherche rapide',
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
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
    searchController.dispose();

    if (!context.mounted || picked == null) return;
    if (!picked.enabled) {
      _showSnack(context, '${picked.name} bientôt disponible.');
      return;
    }
    _openService(context, picked.name);
  }

  @override
  Widget build(BuildContext context) {
    final services = <_ServiceItem>[
      _ServiceItem(
        serviceKey: 'services',
        name: 'Seza Talk',
        icon: Icons.support_agent_rounded,
        color: sezaAssistantAccent,
        assetPath: _agentAvatarAsset,
        enabled: true,
      ),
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
        serviceKey: 'boutik',
        name: 'Seza Boutik',
        icon: Icons.point_of_sale_rounded,
        color: const Color(0xFF22C55E),
        enabled: _isServiceEnabled('boutik'),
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

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: const Text(
          'Services',
          style: TextStyle(color: moncashOrange, fontWeight: FontWeight.w900),
        ),
        actions: [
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
            tooltip: 'Modifier profil',
            onPressed: () => _openProfile(context),
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
          IconButton(
            tooltip: 'Recherche rapide',
            onPressed: () => _openServiceFinder(context, services),
            icon: const Icon(Icons.search_rounded),
          ),
          _serviceAiActionButton(
            context,
            serviceKey: 'services',
            resellerId: resellerId,
          ),
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout_rounded),
          ),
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
                    onTap: () {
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
                      _openService(context, service.name);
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
                                          (context, error, stackTrace) => Icon(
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
    );
  }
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

class _MoncashGatewayRequestInput {
  final double amountHtg;
  final String moncashPhone;

  const _MoncashGatewayRequestInput({
    required this.amountHtg,
    required this.moncashPhone,
  });
}

enum _AddMoneyGateway { moncash, natcash, stripe, applePay, paypal }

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
