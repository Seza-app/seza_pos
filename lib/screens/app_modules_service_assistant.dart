part of 'app_modules.dart';

class SezaServiceAssistantScreen extends StatefulWidget {
  final String resellerId;
  final String? merchantId;
  final String serviceKey;
  final String title;
  final String subtitle;
  final Color accentColor;
  final SezaAiLanguage? initialLanguage;

  const SezaServiceAssistantScreen({
    super.key,
    required this.resellerId,
    this.merchantId,
    this.serviceKey = 'services',
    this.title = 'SezaPay Assistant',
    this.subtitle = 'Ask about today\'s sales and transactions.',
    this.accentColor = sezaAssistantAccent,
    this.initialLanguage,
  });

  @override
  State<SezaServiceAssistantScreen> createState() =>
      _SezaServiceAssistantScreenState();
}

class _SezaServiceAssistantScreenState
    extends State<SezaServiceAssistantScreen> {
  static const Color bg = Color(0xFF0B1120);
  static const Color card = Color(0xFF121A2B);
  static const Color stroke = Color(0xFF1E293B);
  static const Color ink = Color(0xFFE2E8F0);
  static const Color muted = Color(0xFF94A3B8);
  static const Color bubbleAssistant = Color(0xFF1E293B);

  final MerchantAssistantApi _api = MerchantAssistantApi();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  late final SezaServiceAiAssistant _serviceAssistant =
      SezaServiceAiAssistant.forKey(widget.serviceKey);

  late List<_ServiceAssistantMessage> _messages;
  late List<String> _suggestions;
  late SezaAiLanguage _language;
  bool _isSending = false;
  bool _isListening = false;
  bool _speechReady = false;
  bool _speechInitializing = false;
  bool _nfcAvailable = false;
  bool _nfcChecking = false;
  bool _nfcScanning = false;
  bool _seeded = false;
  String _transcript = '';
  String _nfcStatus = 'Tap "Check NFC" to begin.';
  String _nfcLastTag = '';
  String? _speechLocaleId;
  double _soundLevel = 0.0;
  String? _previousResponseId;
  Map<String, dynamic>? _lastSummary;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _language =
        widget.initialLanguage ??
        SezaAiLanguage.sezaSupportDefault(
          Localizations.maybeLocaleOf(context)?.languageCode,
        );
    _messages = <_ServiceAssistantMessage>[
      _ServiceAssistantMessage(
        role: _ServiceAssistantRole.assistant,
        text: _welcomeText(_language),
        createdAt: DateTime.now(),
      ),
    ];
    _suggestions = _promptSuggestions(_language);
    _seeded = true;
  }

  @override
  void dispose() {
    unawaited(_speech.cancel());
    if (_nfcScanning) {
      unawaited(NfcManager.instance.stopSession());
    }
    _controller.dispose();
    _scrollController.dispose();
    _api.dispose();
    super.dispose();
  }

  Future<void> _checkNfcAvailability() async {
    if (_nfcChecking) return;
    setState(() => _nfcChecking = true);
    try {
      final available = await NfcManager.instance.isAvailable();
      if (!mounted) return;
      setState(() {
        _nfcAvailable = available;
        _nfcStatus = available
            ? 'NFC is available. Tap "Scan Tag".'
            : 'NFC is not available on this device.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _nfcAvailable = false;
        _nfcStatus = 'Failed to check NFC availability.';
      });
    } finally {
      if (mounted) {
        setState(() => _nfcChecking = false);
      }
    }
  }

  Future<void> _scanNfcTag() async {
    if (_nfcScanning) return;
    if (!_nfcAvailable) {
      await _checkNfcAvailability();
      if (!_nfcAvailable || !mounted) return;
    }

    setState(() {
      _nfcScanning = true;
      _nfcStatus = 'Hold a tag near the phone...';
    });

    NfcManager.instance.startSession(
      onDiscovered: (NfcTag tag) async {
        if (!mounted) return;
        final payload = tag.data.toString();
        setState(() {
          _nfcLastTag = payload;
          _nfcStatus = 'Tag read successfully.';
          _nfcScanning = false;
        });
        await NfcManager.instance.stopSession();
      },
      onError: (error) async {
        if (!mounted) return;
        setState(() {
          _nfcStatus = 'NFC scan failed: ${error.message}';
          _nfcScanning = false;
        });
        await NfcManager.instance.stopSession(errorMessage: error.message);
      },
    );
  }

  Widget _nfcTestCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.nfc_rounded, color: widget.accentColor),
              const SizedBox(width: 8),
              const Text(
                'NFC Test',
                style: TextStyle(color: ink, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _nfcStatus,
            style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _nfcChecking ? null : _checkNfcAvailability,
                  icon: const Icon(Icons.settings_input_antenna_rounded),
                  label: Text(_nfcChecking ? 'Checking...' : 'Check NFC'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_nfcScanning || !_nfcAvailable)
                      ? null
                      : _scanNfcTag,
                  icon: const Icon(Icons.nfc_rounded),
                  label: Text(_nfcScanning ? 'Scanning...' : 'Scan Tag'),
                ),
              ),
            ],
          ),
          if (_nfcLastTag.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: stroke),
              ),
              child: Text(
                _nfcLastTag,
                style: const TextStyle(
                  color: Color(0xFFCBD5F5),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _assistantName(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'XSeza';
      case SezaAiLanguage.ht:
        return 'XSeza';
      case SezaAiLanguage.en:
        return 'XSeza';
    }
  }

  String _assistantTagline(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Je reponds a vos questions POS.';
      case SezaAiLanguage.ht:
        return 'Ede ok tout kestyon POS ou.';
      case SezaAiLanguage.en:
        return 'Here to answer POS questions.';
    }
  }

  String _statusText(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Agent virtuel en service!';
      case SezaAiLanguage.ht:
        return 'Ajan Vityel nan sevis!';
      case SezaAiLanguage.en:
        return 'Virtual agent online';
    }
  }

  Widget _breadcrumbHeader() {
    final serviceName = _serviceDisplayName(widget.serviceKey);
    final label = 'XSeza ---> $serviceName';
    final baseStyle = const TextStyle(
      color: ink,
      fontWeight: FontWeight.w900,
      fontSize: 16,
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 8),
            child: child,
          ),
        );
      },
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: baseStyle,
          children: [
            const TextSpan(text: 'XSeza '),
            TextSpan(
              text: '---> ',
              style: baseStyle.copyWith(color: muted),
            ),
            TextSpan(
              text: serviceName,
              style: baseStyle.copyWith(color: widget.accentColor),
            ),
          ],
        ),
      ),
    );
  }

  String _welcomeText(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Bonjour! Posez-moi vos questions sur les ventes du jour.';
      case SezaAiLanguage.ht:
        return 'Bonjou! Poze kestyon sou vant jodi a.';
      case SezaAiLanguage.en:
        return 'Hi! Ask me about today\'s sales.';
    }
  }

  String _inputHint(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Ecrivez votre question...';
      case SezaAiLanguage.ht:
        return 'Ekri kestyon ou...';
      case SezaAiLanguage.en:
        return 'Type your question...';
    }
  }

  List<String> _promptSuggestions(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return const <String>[
          'Montant total aujourd\'hui',
          'Combien de transactions aujourd\'hui?',
          'Resume des ventes du jour',
          'Ventes du jour',
        ];
      case SezaAiLanguage.ht:
        return const <String>[
          'Montan total jodi a',
          'Konbyen tranzaksyon jodi a?',
          'Rezime vant jodi a',
          'Vant jodia',
        ];
      case SezaAiLanguage.en:
        return const <String>[
          'Total sales today',
          'How many transactions today?',
          'Sales summary today',
          'Today sales total',
        ];
    }
  }

  String _listeningLabel(SezaAiLanguage language) {
    if (_isListening) {
      switch (language) {
        case SezaAiLanguage.fr:
          return 'J\'ecoute...';
        case SezaAiLanguage.ht:
          return 'M ap koute...';
        case SezaAiLanguage.en:
          return 'Listening...';
      }
    }
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Touchez le micro pour parler.';
      case SezaAiLanguage.ht:
        return 'Tape sou mikwo a pou pale.';
      case SezaAiLanguage.en:
        return 'Tap the mic to talk.';
    }
  }

  String _speechPermissionDeniedText() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Autorisation micro requise.';
      case SezaAiLanguage.ht:
        return 'Nou bezwen otorizasyon mikwo.';
      case SezaAiLanguage.en:
        return 'Microphone permission required.';
    }
  }

  String _speechUnavailableText() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Reconnaissance vocale indisponible.';
      case SezaAiLanguage.ht:
        return 'Vwa pa disponib sou aparey sa.';
      case SezaAiLanguage.en:
        return 'Speech recognition is not available.';
    }
  }

  String _voicePromptText(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Dites: "Combien ai-je vendu aujourd\'hui?"';
      case SezaAiLanguage.ht:
        return 'Di: "Konbyen mwen vann jodi a?"';
      case SezaAiLanguage.en:
        return 'Say: "How much did I sell today?"';
    }
  }

  Future<bool> _ensureSpeechReady() async {
    if (_speechReady) return true;
    if (_speechInitializing) return false;
    _speechInitializing = true;
    try {
      final micStatus = await Permission.microphone.request();
      if (!micStatus.isGranted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_speechPermissionDeniedText())),
          );
        }
        return false;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final speechStatus = await Permission.speech.request();
        if (!speechStatus.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(_speechPermissionDeniedText())),
            );
          }
          return false;
        }
      }

      final available = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
        debugLogging: false,
      );
      _speechReady = available;
      if (!available && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_speechUnavailableText())));
      }
      _speechLocaleId = await _resolveSpeechLocale();
      return available;
    } catch (_) {
      _speechReady = false;
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_speechUnavailableText())));
      }
      return false;
    } finally {
      _speechInitializing = false;
    }
  }

  Future<String?> _resolveSpeechLocale() async {
    try {
      final locales = await _speech.locales();
      stt.LocaleName? match;
      switch (_language) {
        case SezaAiLanguage.fr:
          match = locales.firstWhere(
            (l) => l.localeId.toLowerCase().startsWith('fr'),
            orElse: () => locales.first,
          );
          break;
        case SezaAiLanguage.ht:
          match = locales.firstWhere(
            (l) => l.localeId.toLowerCase().startsWith('ht'),
            orElse: () => locales.first,
          );
          break;
        case SezaAiLanguage.en:
          match = locales.firstWhere(
            (l) => l.localeId.toLowerCase().startsWith('en'),
            orElse: () => locales.first,
          );
          break;
      }
      return match.localeId;
    } catch (_) {
      return null;
    }
  }

  Future<void> _startListening() async {
    if (_isSending) return;
    final ready = await _ensureSpeechReady();
    if (!ready || !mounted) return;
    setState(() {
      _isListening = true;
      _transcript = '';
      _soundLevel = 0.0;
    });
    try {
      await _speech.listen(
        onResult: _onSpeechResult,
        onSoundLevelChange: _onSoundLevelChange,
        localeId: _speechLocaleId,
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 2),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isListening = false);
    }
  }

  Future<void> _stopListening({bool submit = true}) async {
    if (!_isListening) return;
    await _speech.stop();
    if (!mounted) return;
    final finalText = _transcript.trim();
    setState(() {
      _isListening = false;
      _soundLevel = 0.0;
      _transcript = '';
    });
    if (submit && finalText.isNotEmpty) {
      _handleVoiceTranscript(finalText);
    }
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (!mounted) return;
    setState(() {
      _transcript = result.recognizedWords;
    });
    if (result.finalResult) {
      unawaited(_stopListening(submit: true));
    }
  }

  void _onSoundLevelChange(double level) {
    if (!mounted) return;
    final normalized = (level + 50) / 50;
    setState(() => _soundLevel = normalized.clamp(0.0, 1.0));
  }

  void _onSpeechStatus(String status) {
    if (!mounted) return;
    if (status == 'done' || status == 'notListening') {
      if (_isListening) {
        unawaited(_stopListening(submit: true));
      }
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    if (!mounted) return;
    setState(() => _isListening = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_speechUnavailableText())));
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 100,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _appendAssistantMessage(String text) {
    setState(() {
      _messages.add(
        _ServiceAssistantMessage(
          role: _ServiceAssistantRole.assistant,
          text: text,
          createdAt: DateTime.now(),
        ),
      );
    });
    _scrollToEnd();
  }

  String _formatBulletList(List<String> items) {
    if (items.isEmpty) return '';
    return items.map((item) => '• $item').join('\n');
  }

  Future<String?> _promptText({
    required String title,
    required String hint,
    required String actionLabel,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(hintText: hint),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: Text(actionLabel),
            ),
          ],
        );
      },
    );
    return result?.trim().isEmpty ?? true ? null : result;
  }

  Future<void> _handleDailySummary() async {
    if (_isSending) return;
    setState(() => _isSending = true);
    try {
      final reply = await _api.dailySummary(
        resellerId: widget.resellerId,
        language: _language,
      );
      if (!mounted) return;
      setState(() => _isSending = false);
      final lines = <String>[reply.summary];
      if (reply.highlights.isNotEmpty) {
        lines.add('');
        lines.add(
          _language == SezaAiLanguage.fr
              ? 'Highlights'
              : _language == SezaAiLanguage.ht
              ? 'Pwen kle'
              : 'Highlights',
        );
        lines.add(_formatBulletList(reply.highlights));
      }
      if (reply.actions.isNotEmpty) {
        lines.add('');
        lines.add(
          _language == SezaAiLanguage.fr
              ? 'Actions'
              : _language == SezaAiLanguage.ht
              ? 'Aksyon'
              : 'Actions',
        );
        lines.add(_formatBulletList(reply.actions));
      }
      _appendAssistantMessage(lines.join('\n'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      _appendAssistantMessage(
        _language == SezaAiLanguage.fr
            ? 'Resume indisponible.'
            : _language == SezaAiLanguage.ht
            ? 'Rezime pa disponib.'
            : 'Summary unavailable.',
      );
    }
  }

  Future<void> _handleSuggestions() async {
    if (_isSending) return;
    setState(() => _isSending = true);
    try {
      final reply = await _api.smartSuggestions(
        resellerId: widget.resellerId,
        language: _language,
      );
      if (!mounted) return;
      setState(() => _isSending = false);
      final lines = <String>[];
      if (reply.suggestions.isNotEmpty) {
        lines.add(
          _language == SezaAiLanguage.fr
              ? 'Suggestions'
              : _language == SezaAiLanguage.ht
              ? 'Konsèy'
              : 'Suggestions',
        );
        lines.add(_formatBulletList(reply.suggestions));
      }
      if (reply.risks.isNotEmpty) {
        lines.add('');
        lines.add(
          _language == SezaAiLanguage.fr
              ? 'Risques'
              : _language == SezaAiLanguage.ht
              ? 'Risk'
              : 'Risks',
        );
        lines.add(_formatBulletList(reply.risks));
      }
      _appendAssistantMessage(
        lines.isEmpty
            ? (_language == SezaAiLanguage.fr
                  ? 'Aucune suggestion pour le moment.'
                  : _language == SezaAiLanguage.ht
                  ? 'Pa gen konsèy pou kounye a.'
                  : 'No suggestions right now.')
            : lines.join('\n'),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      _appendAssistantMessage(
        _language == SezaAiLanguage.fr
            ? 'Suggestions indisponibles.'
            : _language == SezaAiLanguage.ht
            ? 'Konsèy pa disponib.'
            : 'Suggestions unavailable.',
      );
    }
  }

  Future<void> _handleExplainTransaction({String? reference}) async {
    final ref =
        reference ??
        await _promptText(
          title: _language == SezaAiLanguage.fr
              ? 'Reference transaction'
              : _language == SezaAiLanguage.ht
              ? 'Referans tranzaksyon'
              : 'Transaction reference',
          hint: 'TX / Ref / MTCN',
          actionLabel: _language == SezaAiLanguage.fr
              ? 'Expliquer'
              : _language == SezaAiLanguage.ht
              ? 'Eksplike'
              : 'Explain',
        );
    if (ref == null || ref.trim().isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      final reply = await _api.explainTransaction(
        resellerId: widget.resellerId,
        reference: ref.trim(),
        language: _language,
      );
      if (!mounted) return;
      setState(() => _isSending = false);
      final lines = <String>[reply.explanation];
      if (reply.nextSteps.isNotEmpty) {
        lines.add('');
        lines.add(
          _language == SezaAiLanguage.fr
              ? 'Etapes suivantes'
              : _language == SezaAiLanguage.ht
              ? 'Pwochen etap'
              : 'Next steps',
        );
        lines.add(_formatBulletList(reply.nextSteps));
      }
      _appendAssistantMessage(lines.join('\n'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      _appendAssistantMessage(
        _language == SezaAiLanguage.fr
            ? 'Explication indisponible.'
            : _language == SezaAiLanguage.ht
            ? 'Eksplikasyon pa disponib.'
            : 'Explanation unavailable.',
      );
    }
  }

  Future<void> _handleSupportReply({String? message}) async {
    final text =
        message ??
        await _promptText(
          title: _language == SezaAiLanguage.fr
              ? 'Message client'
              : _language == SezaAiLanguage.ht
              ? 'Mesaj kliyan'
              : 'Customer message',
          hint: _language == SezaAiLanguage.fr
              ? 'Ecrivez la demande...'
              : _language == SezaAiLanguage.ht
              ? 'Ekri kestyon an...'
              : 'Type the customer request...',
          actionLabel: _language == SezaAiLanguage.fr
              ? 'Repondre'
              : _language == SezaAiLanguage.ht
              ? 'Reponn'
              : 'Reply',
        );
    if (text == null || text.trim().isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      final reply = await _api.supportReply(
        message: text.trim(),
        language: _language,
      );
      if (!mounted) return;
      setState(() => _isSending = false);
      _appendAssistantMessage(reply.reply);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      _appendAssistantMessage(
        _language == SezaAiLanguage.fr
            ? 'Support indisponible.'
            : _language == SezaAiLanguage.ht
            ? 'Sipò pa disponib.'
            : 'Support unavailable.',
      );
    }
  }

  Future<void> _handleVoiceTranscript(String transcript) async {
    if (_isSending) return;
    try {
      final voice = await _api.voiceCommand(
        transcript: transcript,
        language: _language,
      );
      if (!mounted) return;
      if (voice.intent == 'sales_today') {
        await _handleDailySummary();
        return;
      }
      if (voice.intent == 'support') {
        await _handleSupportReply(message: transcript);
        return;
      }
      if (voice.intent == 'unknown') {
        await _sendMessage(transcript);
        return;
      }
      _appendAssistantMessage(voice.response);
    } catch (_) {
      await _sendMessage(transcript);
    }
  }

  Future<void> _sendMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _isSending) return;

    if (clean.startsWith('/summary') || clean.startsWith('/daily')) {
      await _handleDailySummary();
      return;
    }
    if (clean.startsWith('/suggest')) {
      await _handleSuggestions();
      return;
    }
    if (clean.startsWith('/explain')) {
      final ref = clean.replaceFirst('/explain', '').trim();
      await _handleExplainTransaction(reference: ref.isEmpty ? null : ref);
      return;
    }
    if (clean.startsWith('/support')) {
      final message = clean.replaceFirst('/support', '').trim();
      await _handleSupportReply(message: message.isEmpty ? null : message);
      return;
    }

    if (_isListening) {
      unawaited(_stopListening(submit: false));
    }

    setState(() {
      _isSending = true;
      _messages.add(
        _ServiceAssistantMessage(
          role: _ServiceAssistantRole.user,
          text: clean,
          createdAt: DateTime.now(),
        ),
      );
    });
    _controller.clear();
    _scrollToEnd();

    try {
      final reply = await _api.ask(
        question: clean,
        resellerId: widget.resellerId,
        merchantId: widget.merchantId,
        language: _language,
        previousResponseId: _previousResponseId,
      );

      if (!mounted) return;
      setState(() {
        _isSending = false;
        _previousResponseId = reply.responseId ?? _previousResponseId;
        if (reply.salesSummary.isNotEmpty) {
          _lastSummary = reply.salesSummary;
        }
        _messages.add(
          _ServiceAssistantMessage(
            role: _ServiceAssistantRole.assistant,
            text: reply.answer,
            createdAt: DateTime.now(),
          ),
        );
      });
      _scrollToEnd();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _language == SezaAiLanguage.fr
                ? 'Assistant indisponible pour le moment.'
                : _language == SezaAiLanguage.ht
                ? 'Asistan pa disponib kounye a.'
                : 'Assistant is unavailable right now.',
          ),
        ),
      );
    }
  }

  void _clearConversation() {
    setState(() {
      _messages = <_ServiceAssistantMessage>[
        _ServiceAssistantMessage(
          role: _ServiceAssistantRole.assistant,
          text: _welcomeText(_language),
          createdAt: DateTime.now(),
        ),
      ];
      _previousResponseId = null;
      _suggestions = _promptSuggestions(_language);
    });
    _scrollToEnd();
  }

  void _setLanguage(SezaAiLanguage language) {
    if (_language == language) return;
    setState(() {
      _language = language;
      _suggestions = _promptSuggestions(language);
      _speechLocaleId = null;
    });
  }

  Widget _languageChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: SezaAiLanguage.sezaSupportOrder
          .map((language) {
            final selected = language == _language;
            return ChoiceChip(
              label: Text(language.shortLabel),
              selected: selected,
              onSelected: (_) => _setLanguage(language),
              selectedColor: widget.accentColor,
              backgroundColor: const Color(0xFF111827),
              labelStyle: TextStyle(
                color: selected ? Colors.white : const Color(0xFFCBD5F5),
                fontWeight: FontWeight.w800,
              ),
              showCheckmark: false,
            );
          })
          .toList(growable: false),
    );
  }

  Widget _messageBubble(_ServiceAssistantMessage message) {
    final isUser = message.role == _ServiceAssistantRole.user;
    final bubbleColor = isUser ? widget.accentColor : bubbleAssistant;
    final textColor = isUser ? Colors.white : ink;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
      ),
    );
  }

  Widget _assistantHeader() {
    final subtitle = widget.subtitle.trim();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: stroke),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.accentColor.withValues(alpha: 0.18),
              border: Border.all(
                color: widget.accentColor.withValues(alpha: 0.45),
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                _agentAvatarAsset,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.smart_toy_rounded,
                  color: widget.accentColor,
                  size: 28,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _assistantName(_language),
                  style: TextStyle(
                    color: widget.accentColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _assistantTagline(_language),
                  style: const TextStyle(
                    color: muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                if (subtitle.isNotEmpty && _language == SezaAiLanguage.en) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFFCBD5F5),
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFF22C55E)),
            ),
            child: Row(
              children: [
                const Icon(Icons.circle, color: Color(0xFF22C55E), size: 8),
                const SizedBox(width: 6),
                Text(
                  _statusText(_language),
                  style: const TextStyle(
                    color: Color(0xFFBBF7D0),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _listeningCard() {
    final label = _listeningLabel(_language);
    final transcript = _transcript.trim();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _isListening ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                color: widget.accentColor,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(color: ink, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: CustomPaint(
              painter: _ServiceAssistantWaveformPainter(
                level: _isListening ? _soundLevel : 0.15,
                color: widget.accentColor,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          if (transcript.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              transcript,
              style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }

  List<_QuickActionItem> _quickActions() {
    final items = _suggestions.take(4).toList(growable: false);
    if (items.isEmpty) return const <_QuickActionItem>[];
    final icons = <IconData>[
      Icons.calculate_rounded,
      Icons.receipt_long_rounded,
      Icons.summarize_rounded,
      Icons.trending_up_rounded,
    ];
    return List<_QuickActionItem>.generate(
      items.length,
      (index) => _QuickActionItem(text: items[index], icon: icons[index % 4]),
    );
  }

  Widget _quickActionGrid() {
    final actions = _quickActions();
    if (actions.isEmpty) return const SizedBox.shrink();
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 2.6,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: actions
          .map(
            (item) => InkWell(
              onTap: () => _sendMessage(item.text),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: stroke),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: widget.accentColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        item.icon,
                        color: widget.accentColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _summaryCard() {
    final total = _lastSummary?['totalSalesHTG'];
    final count = _lastSummary?['transactionsCount'];
    final totalLabel = total is num ? total.toStringAsFixed(2) : '--';
    final countLabel = count is num ? count.toString() : '--';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            widget.accentColor.withValues(alpha: 0.32),
            widget.accentColor.withValues(alpha: 0.12),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department, color: widget.accentColor),
              const SizedBox(width: 6),
              Text(
                _language == SezaAiLanguage.fr
                    ? 'Ventes du jour'
                    : _language == SezaAiLanguage.ht
                    ? 'Vant jodia'
                    : 'Today sales',
                style: const TextStyle(color: ink, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'HTG $totalLabel',
            style: const TextStyle(
              color: ink,
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _language == SezaAiLanguage.fr
                ? '$countLabel transactions aujourd\'hui'
                : _language == SezaAiLanguage.ht
                ? '$countLabel tranzaksyon jodi a'
                : '$countLabel transactions today',
            style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _serviceInsightEntry() {
    final insight = _serviceAssistant.insightFor(_language).trim();
    if (insight.isEmpty) return const SizedBox.shrink();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openServiceInsightPage(
          context,
          serviceKey: widget.serviceKey,
          accentColor: widget.accentColor,
          language: _language,
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: stroke),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: widget.accentColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.insights_rounded,
                  color: widget.accentColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _serviceInsightTitle(_language),
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _serviceInsightCtaLabel(_language),
                      style: const TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: widget.accentColor.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_AssistantToolItem> _assistantTools() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return const <_AssistantToolItem>[
          _AssistantToolItem(
            tool: _AssistantTool.dailySummary,
            label: 'Resume journalier',
            icon: Icons.summarize_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.suggestions,
            label: 'Suggestions rapides',
            icon: Icons.tips_and_updates_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.explain,
            label: 'Expliquer transaction',
            icon: Icons.help_outline_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.support,
            label: 'Reponse support',
            icon: Icons.support_agent_rounded,
          ),
        ];
      case SezaAiLanguage.ht:
        return const <_AssistantToolItem>[
          _AssistantToolItem(
            tool: _AssistantTool.dailySummary,
            label: 'Rezime jodi a',
            icon: Icons.summarize_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.suggestions,
            label: 'Konsèy rapid',
            icon: Icons.tips_and_updates_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.explain,
            label: 'Eksplike tranzaksyon',
            icon: Icons.help_outline_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.support,
            label: 'Repons sipò',
            icon: Icons.support_agent_rounded,
          ),
        ];
      case SezaAiLanguage.en:
        return const <_AssistantToolItem>[
          _AssistantToolItem(
            tool: _AssistantTool.dailySummary,
            label: 'Daily summary',
            icon: Icons.summarize_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.suggestions,
            label: 'Smart suggestions',
            icon: Icons.tips_and_updates_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.explain,
            label: 'Explain transaction',
            icon: Icons.help_outline_rounded,
          ),
          _AssistantToolItem(
            tool: _AssistantTool.support,
            label: 'Support reply',
            icon: Icons.support_agent_rounded,
          ),
        ];
    }
  }

  Future<void> _runAssistantTool(_AssistantTool tool) async {
    switch (tool) {
      case _AssistantTool.dailySummary:
        await _handleDailySummary();
        break;
      case _AssistantTool.suggestions:
        await _handleSuggestions();
        break;
      case _AssistantTool.explain:
        await _handleExplainTransaction();
        break;
      case _AssistantTool.support:
        await _handleSupportReply();
        break;
    }
  }

  Widget _assistantToolsGrid() {
    final tools = _assistantTools();
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 2.4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: tools
          .map(
            (item) => InkWell(
              onTap: () => _runAssistantTool(item.tool),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: stroke),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: widget.accentColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        item.icon,
                        color: widget.accentColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _inputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: card,
        border: Border(top: BorderSide(color: stroke)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.send,
              onSubmitted: _sendMessage,
              style: const TextStyle(color: ink),
              decoration: InputDecoration(
                hintText: _inputHint(_language),
                filled: true,
                fillColor: const Color(0xFF0F172A),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF1E293B)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: widget.accentColor, width: 1.6),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 46,
            width: 46,
            child: ElevatedButton(
              onPressed: _isSending
                  ? null
                  : () => _sendMessage(_controller.text),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.zero,
                backgroundColor: widget.accentColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _voicePromptCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: stroke),
      ),
      child: Text(
        _voicePromptText(_language),
        style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _micBar() {
    return Container(
      padding: const EdgeInsets.only(bottom: 18, top: 6),
      child: Center(
        child: GestureDetector(
          onTap: _isListening ? _stopListening : _startListening,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  widget.accentColor,
                  widget.accentColor.withValues(alpha: 0.7),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.accentColor.withValues(alpha: 0.4),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Icon(
              _isListening ? Icons.stop_rounded : Icons.mic_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
        ),
      ),
    );
  }

  Widget _background() {
    return Positioned.fill(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0B1120), Color(0xFF111827)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -90,
              right: -70,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accentColor.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              bottom: -120,
              left: -80,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accentColor.withValues(alpha: 0.08),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          _background(),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.arrow_back, color: widget.accentColor),
                      ),
                      Expanded(child: _breadcrumbHeader()),
                      IconButton(
                        tooltip: 'Clear',
                        onPressed: _clearConversation,
                        icon: Icon(
                          Icons.restart_alt_rounded,
                          color: widget.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: _assistantHeader(),
                ),
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    children: [
                      _listeningCard(),
                      const SizedBox(height: 12),
                      _quickActionGrid(),
                      const SizedBox(height: 12),
                      _assistantToolsGrid(),
                      const SizedBox(height: 12),
                      _nfcTestCard(),
                      const SizedBox(height: 12),
                      _summaryCard(),
                      const SizedBox(height: 12),
                      _serviceInsightEntry(),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Icon(
                            Icons.forum_rounded,
                            color: muted,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _language == SezaAiLanguage.fr
                                ? 'Conversation'
                                : _language == SezaAiLanguage.ht
                                ? 'Konvesasyon'
                                : 'Conversation',
                            style: const TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ..._messages.map(_messageBubble),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _languageChips(),
                  ),
                ),
                const SizedBox(height: 8),
                _inputBar(),
                _voicePromptCard(),
                _micBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _serviceDisplayName(String serviceKey) {
    switch (serviceKey.trim().toLowerCase()) {
      case 'moncash':
        return 'MonCash';
      case 'sezapay':
        return 'SezaPay';
      case 'topup':
        return 'Topup';
      case 'esim':
        return 'eSIM';
      case 'carnetplus':
        return 'Carnet+';
      case 'transfert':
      case 'transfer':
      case 'ria':
        return 'Ria Transfer';
      case 'boutik':
        return 'Boutik';
      case 'natcash':
        return 'NatCash';
      case 'sogebank':
        return 'Sogebank';
      case 'unibank':
        return 'Unibank';
      case 'services':
      default:
        return 'Services';
    }
  }

  String _serviceInsightTitle(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Conseil du service';
      case SezaAiLanguage.ht:
        return 'Konsèy sevis la';
      case SezaAiLanguage.en:
        return 'Service Tip';
    }
  }

  String _serviceInsightCtaLabel(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Voir le guide complet';
      case SezaAiLanguage.ht:
        return 'Wè gid konplè a';
      case SezaAiLanguage.en:
        return 'View full guide';
    }
  }

  void _openServiceInsightPage(
    BuildContext context, {
    required String serviceKey,
    required Color accentColor,
    required SezaAiLanguage language,
  }) {
    final profile = _serviceAssistant;
    final insight = profile.insightFor(language);
    final overview = profile.welcomeFor(language);
    final prompts = profile.quickPromptsFor(language);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.85,
          minChildSize: 0.35,
          builder: (_, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: stroke,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.insights_rounded,
                        color: accentColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _serviceInsightTitle(language),
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: stroke),
                  ),
                  child: Text(
                    insight,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  overview,
                  style: const TextStyle(color: muted, fontSize: 14),
                ),
                if (prompts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ...prompts.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.chevron_right_rounded,
                            color: accentColor,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              p,
                              style: const TextStyle(
                                color: ink,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

enum _ServiceAssistantRole { user, assistant }

class _ServiceAssistantMessage {
  final _ServiceAssistantRole role;
  final String text;
  final DateTime createdAt;

  const _ServiceAssistantMessage({
    required this.role,
    required this.text,
    required this.createdAt,
  });
}

class _QuickActionItem {
  final String text;
  final IconData icon;

  const _QuickActionItem({required this.text, required this.icon});
}

enum _AssistantTool { dailySummary, suggestions, explain, support }

class _AssistantToolItem {
  final _AssistantTool tool;
  final String label;
  final IconData icon;

  const _AssistantToolItem({
    required this.tool,
    required this.label,
    required this.icon,
  });
}

class _ServiceAssistantWaveformPainter extends CustomPainter {
  final double level;
  final Color color;

  _ServiceAssistantWaveformPainter({required this.level, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final phase = level * math.pi * 4;
    final baseAmplitude = size.height * 0.28;
    final dynamicBoost = size.height * 0.65 * level;
    final amplitude = baseAmplitude + dynamicBoost;
    final freq1 = math.pi * 2 / (size.width * 0.75);
    final freq2 = math.pi * 2 / (size.width * 0.32);
    final highlight = Color.lerp(color, Colors.white, 0.35) ?? color;

    final baselinePaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final mainPaint = Paint()
      ..color = color.withValues(alpha: 1.0)
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final highlightPaint = Paint()
      ..color = highlight.withValues(alpha: 0.85)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    const step = 2.0;
    for (double x = 0; x <= size.width; x += step) {
      final t = (x * freq1) + phase;
      final t2 = (x * freq2) + phase * 1.6;
      var wave = (math.sin(t) * 0.7 + math.sin(t2) * 0.3);
      if (wave < 0) {
        wave *= 1.9; // deepen dips
      }
      final y = centerY + wave * amplitude * 0.6;
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawLine(
      Offset(0, centerY),
      Offset(size.width, centerY),
      baselinePaint,
    );
    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, mainPaint);
    canvas.drawPath(path, highlightPaint);
  }

  @override
  bool shouldRepaint(covariant _ServiceAssistantWaveformPainter oldDelegate) {
    return oldDelegate.level != level || oldDelegate.color != color;
  }
}
