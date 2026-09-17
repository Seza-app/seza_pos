import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'package:seza_pos/sezaos/runtime.dart';
import 'package:seza_pos/config/seza_backend_config.dart';
import 'package:seza_pos/session/auth_session_store.dart';
import 'package:seza_pos/screens/app_modules.dart'
    show AppLock, FeedbackFX, ResellerTrackingService, ServiceMenuScreen;

// =====================================================
// LOGIN SCREEN (SezaPay in orange outside the box)
// =====================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String apiBase = SezaBackendConfig.apiBase;
  static const String _trackingAppVersion = '1.0.0';

  static const Color bg = Color(0xFF020617);
  static const Color card = Color(0xFF0B1220);
  static const Color stroke = Color(0xFF1E293B);
  static const Color ink = Color(0xFFE5E7EB);
  static const Color muted = Color(0xFF94A3B8);
  static const Color muted2 = Color(0xFF64748B);
  static const Color primary = Color(0xFF10A5FF);
  static const Color moncashOrange = Color(0xFFF97316);

  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _pinController = TextEditingController();
  final _codeFocusNode = FocusNode();
  final _pinFocusNode = FocusNode();

  bool _loading = false;
  bool _showPin = false;
  String? _error;
  bool _checkingSavedSession = true;

  static const String _logoAsset = 'assets/seza_logo.png';

  // A local HTTP endpoint is used only for the isolated developer/POS setup.
  // Production builds use HTTPS and must never expose a test login shortcut.
  bool get _isLocalDevelopmentApi => apiBase.startsWith('http://');

  void _fillLocalDevelopmentAccount() {
    _codeController.text = 'SEZA-LOCAL-ADMIN';
    _pinController.text = '1234';
    setState(() => _error = null);
  }

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSavedSession());
  }

  Future<void> _restoreSavedSession() async {
    final session = await AuthSessionStore.load();
    if (!mounted) return;

    if (session == null) {
      setState(() => _checkingSavedSession = false);
      return;
    }

    await SezaOsRuntime.instance.bindAuthenticatedSession(
      resellerId: session.resellerId,
      sessionToken: session.sessionToken,
      apiBase: apiBase,
      appVersion: _trackingAppVersion,
      platform: ResellerTrackingService.trackingPlatform(),
      deviceInfo: ResellerTrackingService.trackingDeviceInfo(),
    );
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceMenuScreen(
          resellerId: session.resellerId,
          agentName: session.agentName,
          accessCode: session.accessCode,
          token: session.token,
          sessionToken: session.sessionToken,
          canTransfer: session.canTransfer,
          serviceAccess: session.serviceAccess,
          walletBalanceHTG: session.walletBalanceHTG,
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted2, fontWeight: FontWeight.w800),
      filled: true,
      fillColor: const Color(0xFF0A1020),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEF4444)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.6),
      ),
    );
  }

  void _focusAndShowKeyboard(FocusNode node) {
    FocusScope.of(context).requestFocus(node);
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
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
            color: Colors.black54,
            blurRadius: 22,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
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

  Future<void> _openWhatsAppSupport() async {
    final u = Uri.parse(
      'https://wa.me/19549018690?text=Bonjour%2C%20j%27ai%20besoin%20d%27aide%20pour%20mon%20acc%C3%A8s%20SezaPay.',
    );
    final ok = await launchUrl(u, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d'ouvrir WhatsApp.")),
      );
    }
  }

  Future<void> _openLegal(String path) async {
    final u = Uri.parse('https://sezapay.com/legal/$path');
    final ok = await launchUrl(u, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible d'ouvrir le lien.")),
      );
    }
  }

  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final accessCode = _codeController.text.trim();
    final pin = _pinController.text.trim();

    setState(() {
      _error = null;
      _loading = true;
    });

    try {
      final deviceInfo = ResellerTrackingService.trackingDeviceInfo();
      final platform = ResellerTrackingService.trackingPlatform();
      final uri = Uri.parse('$apiBase/api/auth/login');
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'accessCode': accessCode,
              'pin': pin,
              'deviceInfo': deviceInfo,
              'platform': platform,
              'appVersion': _trackingAppVersion,
            }),
          )
          .timeout(const Duration(seconds: 20));

      final data = await _readJson(resp);

      if (resp.statusCode != 200 || data['ok'] != true) {
        setState(
          () => _error = (data['error'] ?? 'Connexion échouée.').toString(),
        );
        await FeedbackFX.fail();
        return;
      }

      final resellerId = (data['resellerId'] ?? '').toString();
      final agentName = (data['agentName'] ?? '').toString();
      final token = (data['token'] ?? '').toString();
      final sessionToken = (data['sessionToken'] ?? token).toString();
      final serviceAccess = _serviceAccessFromLogin(data);
      final canTransfer =
          serviceAccess['transfert'] ?? _hasTransferAccess(data);
      final walletBalanceHTG =
          (data['moncashBalanceHTG'] as num?)?.toDouble() ??
          (data['balanceHTG'] as num?)?.toDouble();

      if (resellerId.isEmpty) {
        setState(() => _error = 'Login OK mais resellerId manquant côté API.');
        await FeedbackFX.fail();
        return;
      }

      await AppLock.ensurePinSet(pin);
      await SezaOsRuntime.instance.provisionAdminPinIfMissing(pin);
      await AuthSessionStore.save(
        AuthSession(
          resellerId: resellerId,
          agentName: agentName,
          accessCode: accessCode,
          token: token,
          sessionToken: sessionToken.isNotEmpty ? sessionToken : token,
          canTransfer: canTransfer,
          serviceAccess: serviceAccess,
          walletBalanceHTG: walletBalanceHTG,
        ),
      );

      await SezaOsRuntime.instance.bindAuthenticatedSession(
        resellerId: resellerId,
        sessionToken: sessionToken.isNotEmpty ? sessionToken : token,
        apiBase: apiBase,
        appVersion: _trackingAppVersion,
        platform: platform,
        deviceInfo: deviceInfo,
      );

      if (!mounted) return;

      await FeedbackFX.success();
      if (!mounted) return;

      final gpsAllowed = await ResellerTrackingService.ensureLocationConsent(
        context,
      );
      await ResellerTrackingService.start(
        resellerId: resellerId,
        sessionToken: sessionToken.isNotEmpty ? sessionToken : token,
        enableGps: gpsAllowed,
        deviceInfo: deviceInfo,
        platform: platform,
        appVersion: _trackingAppVersion,
      );
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ServiceMenuScreen(
            resellerId: resellerId,
            agentName: agentName,
            accessCode: accessCode,
            token: token,
            sessionToken: sessionToken,
            canTransfer: canTransfer,
            serviceAccess: serviceAccess,
            walletBalanceHTG: walletBalanceHTG,
          ),
        ),
      );
    } on TimeoutException {
      setState(() => _error = 'Timeout. Vérifiez Internet / serveur.');
      await FeedbackFX.fail();
    } catch (error) {
      if (_isLocalDevelopmentApi) {
        debugPrint('Local development login network error for $apiBase: $error');
      }
      setState(() => _error = 'Erreur réseau.');
      await FeedbackFX.fail();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _codeFocusNode.dispose();
    _pinFocusNode.dispose();
    _codeController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  bool _hasTransferAccess(Map<String, dynamic> data) {
    final direct =
        (data['canTransfer'] == true) ||
        (data['canMoneyTransfer'] == true) ||
        (data['transferEnabled'] == true) ||
        (data['posTransferEnabled'] == true);
    if (direct) return true;

    bool listHas(dynamic list, Set<String> keys) {
      if (list is! List) return false;
      return list.any((p) => keys.contains(p.toString().toLowerCase().trim()));
    }

    return listHas(data['permissions'], {
          'transfer',
          'money_transfer',
          'pos_transfer',
          'wallet_transfer',
        }) ||
        listHas(data['roles'], {
          'transfer',
          'money_transfer',
          'pos_transfer',
          'wallet_transfer',
        });
  }

  bool _toBool(dynamic value, {bool fallback = false}) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final s = value.toString().trim().toLowerCase();
    if (['1', 'true', 'yes', 'y', 'on', 'active'].contains(s)) return true;
    if (['0', 'false', 'no', 'n', 'off', 'inactive'].contains(s)) return false;
    return fallback;
  }

  bool _pickBool(
    Map<String, dynamic> root,
    Map<String, dynamic> nested,
    List<String> keys, {
    required bool fallback,
  }) {
    for (final key in keys) {
      if (nested.containsKey(key)) {
        return _toBool(nested[key], fallback: fallback);
      }
      if (root.containsKey(key)) {
        return _toBool(root[key], fallback: fallback);
      }
    }
    return fallback;
  }

  Map<String, bool> _serviceAccessFromLogin(Map<String, dynamic> data) {
    final nested = <String, dynamic>{};
    final raw = data['services'];
    if (raw is Map) {
      for (final entry in raw.entries) {
        nested[entry.key.toString()] = entry.value;
      }
    }

    final transferFallback = _hasTransferAccess(data);

    return {
      'sezapay': _pickBool(data, nested, const [
        'sezapay',
        'canSezapay',
        'can_sezapay',
      ], fallback: true),
      'unibank': _pickBool(data, nested, const [
        'unibank',
        'canUnibank',
        'can_unibank',
      ], fallback: true),
      'sogebank': _pickBool(data, nested, const [
        'sogebank',
        'canSogebank',
        'can_sogebank',
      ], fallback: true),
      'esim': _pickBool(data, nested, const [
        'esim',
        'canEsim',
        'can_esim',
      ], fallback: true),
      'moncash': _pickBool(data, nested, const [
        'moncash',
        'canMoncash',
        'can_moncash',
      ], fallback: true),
      'carnetplus': _pickBool(data, nested, const [
        'carnetplus',
        'carnet_plus',
        'canCarnetPlus',
        'can_carnet_plus',
      ], fallback: false),
      'kanbizz': _pickBool(data, nested, const [
        'kanbizz',
        'canKanbizz',
        'can_kanbizz',
      ], fallback: false),
      'natcash': _pickBool(data, nested, const [
        'natcash',
        'canNatcash',
        'can_natcash',
      ], fallback: true),
      'topup': _pickBool(data, nested, const [
        'topup',
        'canTopup',
        'can_topup',
      ], fallback: true),
      'boutik': _pickBool(data, nested, const [
        'boutik',
        'canBoutik',
        'can_boutik',
      ], fallback: true),
      'wooliber': _pickBool(data, nested, const [
        'wooliber',
        'canWooliber',
        'can_wooliber',
      ], fallback: true),
      'ria': _pickBool(data, nested, const [
        'ria',
        'canRia',
        'canRemit',
        'can_remit',
      ], fallback: true),
      'transfert': _pickBool(data, nested, const [
        'transfert',
        'transfer',
        'canTransfert',
        'canTransfer',
        'can_transfer',
      ], fallback: transferFallback),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingSavedSession) {
      return const Scaffold(
        backgroundColor: bg,
        body: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: primary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                const Text(
                  'SezaPay',
                  style: TextStyle(
                    color: moncashOrange,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Conformité & Sécurité',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 14,
                    fontWeight: FontWeight.w800, // ✅ slightly bold
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Accès protégé, traçabilité complète.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF7FB8FF),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 16),
                _cardShell(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: stroke),
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  _logoAsset,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Center(
                                        child: Text(
                                          'S',
                                          style: TextStyle(
                                            color: Color(0xFF10A5FF),
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Compte-Entreprise',
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Entrez votre code d’accès et votre PIN\npour accéder au portail sécurisé.',
                          style: TextStyle(
                            color: muted,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (_isLocalDevelopmentApi) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C1B2F),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF10A5FF),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'MODE DÉVELOPPEMENT LOCAL',
                                  style: TextStyle(
                                    color: primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Utilisez uniquement le compte de test local. Aucune donnée de paiement réelle.',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Endpoint de test: $apiBase',
                                  style: const TextStyle(
                                    color: muted2,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _loading
                                      ? null
                                      : _fillLocalDevelopmentAccount,
                                  icon: const Icon(Icons.developer_mode),
                                  label: const Text(
                                    'Utiliser le compte de test',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],
                        const Text(
                          'Code d’accès',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const ValueKey('login_access_code_field'),
                          controller: _codeController,
                          focusNode: _codeFocusNode,
                          autofocus: true,
                          enabled: !_loading,
                          keyboardType: TextInputType.text,
                          autofillHints: const [AutofillHints.username],
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                          decoration: _inputDeco('Seza-000 Port Au Prince'),
                          textInputAction: TextInputAction.next,
                          onTap: () => _focusAndShowKeyboard(_codeFocusNode),
                          onFieldSubmitted: (_) => _pinFocusNode.requestFocus(),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Obligatoire';
                            }
                            if (v.trim().length < 4) return 'Code trop court';
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'PIN / Mot de passe',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const ValueKey('login_pin_field'),
                          controller: _pinController,
                          focusNode: _pinFocusNode,
                          enabled: !_loading,
                          keyboardType: TextInputType.visiblePassword,
                          autofillHints: const [AutofillHints.password],
                          obscureText: !_showPin,
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                          decoration: _inputDeco('PIN secret').copyWith(
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _showPin = !_showPin),
                              icon: Icon(
                                _showPin
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                color: muted2,
                              ),
                              tooltip: _showPin
                                  ? 'Masquer le PIN'
                                  : 'Afficher le PIN',
                            ),
                          ),
                          textInputAction: TextInputAction.done,
                          onTap: () => _focusAndShowKeyboard(_pinFocusNode),
                          onFieldSubmitted: (_) => _loading ? null : _login(),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Obligatoire';
                            }
                            if (v.trim().length < 4) return 'PIN trop court';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        if (_error != null)
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: Color(0xFFFCA5A5),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        const SizedBox(height: 16),
                        Opacity(
                          opacity: _loading ? 0.6 : 1,
                          child: InkWell(
                            onTap: _loading ? null : _login,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: double.infinity,
                              height: 56,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF10A5FF),
                                    Color(0xFF6366F1),
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_loading)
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
                                      Icons.lock_open,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      _loading ? 'Connexion…' : 'Se connecter',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Row(
                          children: [
                            Text(
                              '❓',
                              style: TextStyle(
                                color: Color(0xFFEF4444),
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Vous avez oublié votre accès ?',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: _openWhatsAppSupport,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            height: 54,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            decoration: BoxDecoration(
                              color: const Color(0xFF25D366),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x5525D366),
                                  blurRadius: 18,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.chat,
                                    color: Color(0xFF020617),
                                    size: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: const Text(
                                        'Contactez-nous sur WhatsApp',
                                        style: TextStyle(
                                          color: Color(0xFF020617),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _LinkPill('AML', () => _openLegal('aml.html')),
                    _LinkPill('2FA', () => _openLegal('2fa.html')),
                    _LinkPill('Audit', () => _openLegal('audit.html')),
                    _LinkPill(
                      'Chiffrement',
                      () => _openLegal('chiffrement.html'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  '© SezaPay • Haiti',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkPill extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _LinkPill(this.text, this.onTap);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF0B1220),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFF1E293B)),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Color(0xFF7FB8FF),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}
