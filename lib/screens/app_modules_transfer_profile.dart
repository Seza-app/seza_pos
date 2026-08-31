part of 'app_modules.dart';

class PosTransferWebViewScreen extends StatefulWidget {
  final String url;
  final String title;
  final String? resellerId;
  final String serviceKey;

  const PosTransferWebViewScreen({
    super.key,
    required this.url,
    required this.title,
    this.resellerId,
    this.serviceKey = 'transfer',
  });

  @override
  State<PosTransferWebViewScreen> createState() =>
      _PosTransferWebViewScreenState();
}

class ResellerProfileScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;

  const ResellerProfileScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
  });

  @override
  State<ResellerProfileScreen> createState() => _ResellerProfileScreenState();
}

class _ResellerProfileScreenState extends State<ResellerProfileScreen> {
  final String apiBase = SezaBackendConfig.apiBase;

  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _businessName = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _nifOrCin = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _ok;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _fullName.dispose();
    _businessName.dispose();
    _phone.dispose();
    _email.dispose();
    _city.dispose();
    _address.dispose();
    _nifOrCin.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
      _ok = null;
    });
    try {
      final uri = Uri.parse(
        '$apiBase/api/reseller/profile?resellerId=${Uri.encodeComponent(widget.resellerId)}',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 20));
      final decoded = jsonDecode(resp.body);
      if (resp.statusCode != 200) {
        setState(
          () => _error = decoded['error'] ?? 'Erreur chargement profil.',
        );
      } else {
        final p = (decoded['profile'] ?? {}) as Map<String, dynamic>;
        _fullName.text = (p['full_name'] ?? '').toString();
        _businessName.text = (p['business_name'] ?? '').toString();
        _phone.text = (p['phone'] ?? '').toString();
        _email.text = (p['email'] ?? '').toString();
        _city.text = (p['city'] ?? '').toString();
        _address.text = (p['address'] ?? '').toString();
        final nif = (p['nif'] ?? '').toString();
        final cin = (p['cin'] ?? '').toString();
        _nifOrCin.text = (nif.isNotEmpty ? nif : cin);
      }
    } catch (e) {
      setState(() => _error = 'Erreur réseau profil.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
      _ok = null;
    });
    try {
      final uri = Uri.parse('$apiBase/api/reseller/profile');
      final body = {
        'resellerId': widget.resellerId,
        'full_name': _fullName.text.trim(),
        'business_name': _businessName.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'city': _city.text.trim(),
        'address': _address.text.trim(),
        'nif_or_cin': _nifOrCin.text.trim(),
      };
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      final decoded = jsonDecode(resp.body);
      if (resp.statusCode != 200) {
        setState(
          () => _error = decoded['error'] ?? 'Erreur sauvegarde profil.',
        );
      } else {
        final bn = _businessName.text.trim();
        setState(() => _ok = 'Profil enregistré.');
        if (mounted) {
          Navigator.pop(context, {'business_name': bn});
        }
      }
    } catch (e) {
      setState(() => _error = 'Erreur réseau sauvegarde.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _inputDeco(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF64748B),
        fontWeight: FontWeight.w800,
      ),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF0EA5E9), width: 1.6),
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

  Widget _label(String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        t,
        style: const TextStyle(
          color: Color(0xFF0F172A),
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF1F5F9),
        elevation: 0,
        title: const Text(
          'Profil',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A000000),
                        blurRadius: 10,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Veuillez saisir des informations réelles. NIF, CIN et téléphone doivent correspondre.",
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _label('Nom complet'),
                        TextFormField(
                          controller: _fullName,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: _inputDeco('Nom complet'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoire'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _label("Nom de l'entreprise"),
                        TextFormField(
                          controller: _businessName,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: _inputDeco("Nom de l'entreprise"),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoire'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _label('Téléphone'),
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: _inputDeco(
                            'Téléphone',
                          ).copyWith(prefixText: '+509 '),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoire'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _label('Email'),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: _inputDeco('Email'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoire'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _label('Ville'),
                        TextFormField(
                          controller: _city,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: _inputDeco('Ville'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoire'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _label('Adresse'),
                        TextFormField(
                          controller: _address,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: _inputDeco('Adresse'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoire'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _label('NIF ou CIN'),
                        TextFormField(
                          controller: _nifOrCin,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: _inputDeco('NIF ou CIN'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Obligatoire'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        if (_error != null)
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: Color(0xFFB91C1C),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        if (_ok != null)
                          Text(
                            _ok!,
                            style: const TextStyle(
                              color: Color(0xFF15803D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _saving ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0EA5E9),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Enregistrer',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _PosTransferWebViewScreenState extends State<PosTransferWebViewScreen> {
  late final WebViewController _controller;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) => setState(() => _progress = p / 100.0),
          onNavigationRequest: (request) {
            if (request.url == 'seza://services') {
              if (mounted) Navigator.pop(context);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          _serviceAiActionButton(
            context,
            serviceKey: widget.serviceKey,
            resellerId: widget.resellerId,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_progress < 1)
            LinearProgressIndicator(
              value: _progress,
              backgroundColor: const Color(0xFF0B1220),
              color: const Color(0xFF10A5FF),
              minHeight: 2,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: _serviceAssistantSection(
              context,
              serviceKey: widget.serviceKey,
              resellerId: widget.resellerId ?? '',
              accentColor: const Color(0xFF10A5FF),
            ),
          ),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
