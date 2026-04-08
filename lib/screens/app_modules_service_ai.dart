part of 'app_modules.dart';

const Color sezaAssistantAccent = Color(0xFFF59E0B);
const String _agentAvatarAsset = 'assets/ai.JPG';

String _serviceDisplayName(String key) {
  switch (key.trim().toLowerCase()) {
    case 'moncash':
      return 'MonCash';
    case 'sezapay':
      return 'SezaPay';
    case 'topup':
      return 'Topup';
    case 'transfer':
    case 'transfert':
      return 'Transfer';
    case 'carnetplus':
      return 'Carnet+';
    case 'esim':
      return 'eSIM';
    case 'services':
    default:
      return 'Services';
  }
}

String _serviceInsightTitle(SezaAiLanguage language) {
  switch (language) {
    case SezaAiLanguage.fr:
      return 'Insight du service';
    case SezaAiLanguage.ht:
      return 'Insight sevis la';
    case SezaAiLanguage.en:
      return 'Service insight';
  }
}

String _serviceInsightCtaLabel(SezaAiLanguage language) {
  switch (language) {
    case SezaAiLanguage.fr:
      return 'Ouvrir l insight';
    case SezaAiLanguage.ht:
      return 'Louvri insight la';
    case SezaAiLanguage.en:
      return 'Open insight';
  }
}

void _openServiceInsightPage(
  BuildContext context, {
  required String serviceKey,
  required Color accentColor,
  SezaAiLanguage? language,
}) {
  final resolvedLanguage =
      language ??
      SezaAiLanguage.sezaSupportDefault(
        Localizations.maybeLocaleOf(context)?.languageCode,
      );
  final assistant = SezaServiceAiAssistant.forKey(serviceKey);
  final insight = assistant.insightFor(resolvedLanguage).trim();
  if (insight.isEmpty) return;

  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => _ServiceInsightScreen(
        serviceKey: serviceKey,
        accentColor: accentColor,
        language: resolvedLanguage,
        insight: insight,
      ),
    ),
  );
}

String _serviceAssistantTitle(String key) {
  switch (key.trim().toLowerCase()) {
    case 'moncash':
      return 'MonCash Assistant';
    case 'sezapay':
      return 'SezaPay Assistant';
    case 'topup':
      return 'Topup Assistant';
    case 'transfer':
    case 'transfert':
      return 'Transfer Assistant';
    case 'carnetplus':
      return 'Carnet+ Assistant';
    case 'esim':
      return 'eSIM Assistant';
    case 'services':
    default:
      return 'Seza Services Assistant';
  }
}

String _serviceAssistantSubtitle(String key) {
  switch (key.trim().toLowerCase()) {
    case 'moncash':
      return 'Ask about today\'s MonCash sales and transactions.';
    case 'sezapay':
      return 'Ask about SezaPay sales and transactions.';
    case 'topup':
      return 'Ask about topup activity and today\'s totals.';
    case 'transfer':
    case 'transfert':
      return 'Ask about transfer activity and status.';
    case 'carnetplus':
      return 'Ask about Carnet+ sales and daily totals.';
    case 'esim':
      return 'Ask about eSIM sales and activation status.';
    case 'services':
    default:
      return 'Ask about today\'s sales and transactions.';
  }
}

String _serviceAssistantStatusLabel(SezaAiLanguage language) {
  switch (language) {
    case SezaAiLanguage.fr:
      return 'Agent virtuel en service!';
    case SezaAiLanguage.ht:
      return 'Ajan Vityel nan sevis!';
    case SezaAiLanguage.en:
      return 'Virtual agent online';
  }
}

String _serviceAssistantCtaLabel(SezaAiLanguage language) {
  switch (language) {
    case SezaAiLanguage.fr:
      return 'Ouvrir l assistant IA';
    case SezaAiLanguage.ht:
      return 'Louvri asistan IA';
    case SezaAiLanguage.en:
      return 'Open AI Assistant';
  }
}

String _serviceAssistantPromptLabel(SezaAiLanguage language) {
  switch (language) {
    case SezaAiLanguage.fr:
      return 'Suggestions';
    case SezaAiLanguage.ht:
      return 'Sijesyon';
    case SezaAiLanguage.en:
      return 'Suggestions';
  }
}

Widget _serviceAssistantSection(
  BuildContext context, {
  required String serviceKey,
  required String resellerId,
  Color? accentColor,
  Color? backgroundColor,
  Color? borderColor,
  Color? titleColor,
  Color? bodyColor,
}) {
  final language = SezaAiLanguage.sezaSupportDefault(
    Localizations.maybeLocaleOf(context)?.languageCode,
  );
  final assistant = SezaServiceAiAssistant.forKey(serviceKey);
  final accent = accentColor ?? ServiceMenuScreen.moncashOrange;
  final surface = backgroundColor ?? ServiceMenuScreen.card;
  final stroke = borderColor ?? ServiceMenuScreen.stroke;
  final title = titleColor ?? ServiceMenuScreen.ink;
  final body = bodyColor ?? ServiceMenuScreen.muted;
  final insight = assistant.insightFor(language).trim();
  final prompts = assistant
      .quickPromptsFor(language)
      .take(3)
      .toList(growable: false);

  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: stroke),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.9),
                    accent.withValues(alpha: 0.6),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: CircleAvatar(
                  backgroundColor: const Color(0xFF0F172A),
                  backgroundImage: const AssetImage(_agentAvatarAsset),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    assistant.titleFor(language),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    assistant.subtitleFor(language),
                    style: TextStyle(
                      color: body,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Text(
                _serviceAssistantStatusLabel(language),
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
        if (insight.isNotEmpty) ...[
          const SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openServiceInsightPage(
                context,
                serviceKey: serviceKey,
                accentColor: accent,
                language: language,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.insights_rounded, color: accent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _serviceInsightTitle(language),
                        style: TextStyle(
                          color: title,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Text(
                      _serviceInsightCtaLabel(language),
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: accent.withValues(alpha: 0.8),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (prompts.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            _serviceAssistantPromptLabel(language),
            style: TextStyle(
              color: title,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final prompt in prompts)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    prompt,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _openSezaServiceAiSheet(
              context,
              serviceKey: serviceKey,
              resellerId: resellerId,
            ),
            icon: const Icon(Icons.support_agent_rounded, size: 18),
            label: Text(_serviceAssistantCtaLabel(language)),
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

IconButton _serviceAiActionButton(
  BuildContext context, {
  required String serviceKey,
  String? resellerId,
  String tooltip = 'Talk to chat',
}) {
  return IconButton(
    tooltip: tooltip,
    onPressed: () {
      final safeResellerId = resellerId?.trim() ?? '';
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SezaServiceAssistantScreen(
            resellerId: safeResellerId,
            serviceKey: serviceKey,
            title: _serviceAssistantTitle(serviceKey),
            subtitle: _serviceAssistantSubtitle(serviceKey),
            accentColor: sezaAssistantAccent,
          ),
        ),
      );
    },
    icon: CircleAvatar(
      radius: 14,
      backgroundColor: sezaAssistantAccent.withValues(alpha: 0.15),
      child: ClipOval(
        child: Image.asset(
          _agentAvatarAsset,
          width: 20,
          height: 20,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.support_agent_rounded,
            color: sezaAssistantAccent,
            size: 18,
          ),
        ),
      ),
    ),
  );
}

Future<void> _openSezaServiceAiSheet(
  BuildContext context, {
  required String serviceKey,
  String? resellerId,
}) async {
  final safeResellerId = resellerId?.trim() ?? '';
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SezaServiceAssistantScreen(
        resellerId: safeResellerId,
        serviceKey: serviceKey,
        title: _serviceAssistantTitle(serviceKey),
        subtitle: _serviceAssistantSubtitle(serviceKey),
        accentColor: sezaAssistantAccent,
      ),
    ),
  );
}

class SezaVoiceHomeScreen extends StatelessWidget {
  final String serviceKey;
  final SezaAiLanguage? language;
  final String? resellerId;

  const SezaVoiceHomeScreen({
    super.key,
    this.serviceKey = 'services',
    this.language,
    this.resellerId,
  });

  @override
  Widget build(BuildContext context) {
    final initialLanguage =
        language ??
        SezaAiLanguage.sezaSupportDefault(
          Localizations.maybeLocaleOf(context)?.languageCode,
        );
    return Scaffold(
      backgroundColor: ServiceMenuScreen.bg,
      body: SezaServiceAssistantScreen(
        resellerId: resellerId?.trim() ?? '',
        serviceKey: serviceKey,
        title: _serviceAssistantTitle(serviceKey),
        subtitle: _serviceAssistantSubtitle(serviceKey),
        accentColor: sezaAssistantAccent,
        initialLanguage: initialLanguage,
      ),
    );
  }
}

class _SezaServiceAiSheet extends StatefulWidget {
  const _SezaServiceAiSheet({
    required this.assistant,
    required this.initialLanguage,
    this.fullScreen = false,
    this.resellerId,
  });

  final SezaServiceAiAssistant assistant;
  final SezaAiLanguage initialLanguage;
  final bool fullScreen;
  final String? resellerId;

  @override
  State<_SezaServiceAiSheet> createState() => _SezaServiceAiSheetState();
}

class _SezaServiceAiSheetState extends State<_SezaServiceAiSheet> {
  static const List<IconData> _quickActionIcons = <IconData>[
    Icons.add_circle_rounded,
    Icons.search_rounded,
    Icons.summarize_rounded,
    Icons.analytics_rounded,
  ];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  final stt.SpeechToText _speech = stt.SpeechToText();
  late final List<SezaAiChatMessage> _messages;
  late final List<String> _suggestions;
  late SezaAiLanguage _language;
  bool _closing = false;
  bool _isListening = false;
  bool _assistantLoading = false;
  bool _speechReady = false;
  bool _speechInitializing = false;
  String _transcript = '';
  String? _speechLocaleId;
  double _soundLevel = 0.0;

  @override
  void initState() {
    super.initState();
    _language = widget.initialLanguage;
    _messages = <SezaAiChatMessage>[
      SezaAiChatMessage(
        role: SezaAiChatRole.assistant,
        text: widget.assistant.welcomeFor(_language),
        createdAt: DateTime.now(),
      ),
    ];
    _suggestions = List<String>.from(
      widget.assistant.quickPromptsFor(_language),
    );
    _scrollToEnd();
  }

  @override
  void dispose() {
    _closing = true;
    unawaited(_speech.cancel());
    _controller.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _closing || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _submit([String? seed]) async {
    if (_closing || _assistantLoading) return;
    final text = (seed ?? _controller.text).trim();
    if (text.isEmpty) return;
    if (seed == null) _controller.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    if (_isListening) {
      if (_speechReady) {
        unawaited(_speech.stop());
      }
    }

    final userMessage = SezaAiChatMessage(
      role: SezaAiChatRole.user,
      text: text,
      createdAt: DateTime.now(),
    );
    if (!mounted || _closing) return;
    setState(() {
      _assistantLoading = true;
      _isListening = false;
      _transcript = '';
      _messages.add(userMessage);
    });
    _scrollToEnd();

    try {
      final reply = await widget.assistant.ask(
        text,
        fallbackLanguage: _language,
        resellerId: widget.resellerId,
      );
      if (!mounted || _closing) return;
      setState(() {
        _assistantLoading = false;
        _language = reply.language;
        _messages.add(
          SezaAiChatMessage(
            role: SezaAiChatRole.assistant,
            text: reply.answer,
            createdAt: DateTime.now(),
          ),
        );
        _suggestions
          ..clear()
          ..addAll(reply.followUps);
      });
      _scrollToEnd();
    } catch (_) {
      if (!mounted || _closing) return;
      setState(() {
        _assistantLoading = false;
      });
    }
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    _isListening = false;
    unawaited(_speech.cancel());
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).maybePop();
  }

  void _showSpeechSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _micPermissionDeniedText() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Autorisation micro requise. Activez-la dans les réglages.';
      case SezaAiLanguage.ht:
        return 'Nou bezwen otorizasyon mikwo. Tcheke reglaj yo.';
      case SezaAiLanguage.en:
        return 'Microphone permission required. Enable it in Settings.';
    }
  }

  String _speechPermissionDeniedText() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Autorisation reconnaissance vocale requise.';
      case SezaAiLanguage.ht:
        return 'Nou bezwen otorizasyon rekonesans vwa.';
      case SezaAiLanguage.en:
        return 'Speech recognition permission required.';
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

  String _speechErrorText() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Erreur de reconnaissance vocale.';
      case SezaAiLanguage.ht:
        return 'Ere rekonesans vwa.';
      case SezaAiLanguage.en:
        return 'Speech recognition error.';
    }
  }

  Future<bool> _ensureMicPermission() async {
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      _showSpeechSnack(_micPermissionDeniedText());
      if (micStatus.isPermanentlyDenied) {
        unawaited(openAppSettings());
      }
      if (mounted) {
        _inputFocusNode.requestFocus();
      }
      return false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final speechStatus = await Permission.speech.request();
      if (!speechStatus.isGranted) {
        _showSpeechSnack(_speechPermissionDeniedText());
        if (speechStatus.isPermanentlyDenied) {
          unawaited(openAppSettings());
        }
        if (mounted) {
          _inputFocusNode.requestFocus();
        }
        return false;
      }
    }
    return true;
  }

  Future<bool> _ensureSpeechReady() async {
    if (_speechReady) return true;
    if (_speechInitializing) return false;
    _speechInitializing = true;

    try {
      final micOk = await _ensureMicPermission();
      if (!micOk) {
        return false;
      }

      final available = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
        debugLogging: false,
      );
      _speechReady = available;
      if (!available) {
        _showSpeechSnack(_speechUnavailableText());
        return false;
      }
      _speechLocaleId = await _resolveSpeechLocale();
      return true;
    } catch (_) {
      _speechReady = false;
      _showSpeechSnack(_speechUnavailableText());
      return false;
    } finally {
      _speechInitializing = false;
    }
  }

  stt.LocaleName? _findLocale(List<stt.LocaleName> locales, String prefix) {
    final lowered = prefix.toLowerCase();
    for (final locale in locales) {
      if (locale.localeId.toLowerCase().startsWith(lowered)) {
        return locale;
      }
    }
    return null;
  }

  Future<String?> _resolveSpeechLocale() async {
    try {
      final locales = await _speech.locales();
      stt.LocaleName? match;
      switch (_language) {
        case SezaAiLanguage.fr:
          match = _findLocale(locales, 'fr');
          break;
        case SezaAiLanguage.ht:
          match =
              _findLocale(locales, 'ht') ??
              _findLocale(locales, 'fr') ??
              _findLocale(locales, 'en');
          break;
        case SezaAiLanguage.en:
          match = _findLocale(locales, 'en');
          break;
      }
      return match?.localeId;
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshSpeechLocale() async {
    if (!_speechReady) return;
    _speechLocaleId = await _resolveSpeechLocale();
  }

  Future<void> _startListening() async {
    final ready = await _ensureSpeechReady();
    if (!ready || _closing) return;
    if (_speechLocaleId == null) {
      _speechLocaleId = await _resolveSpeechLocale();
    }
    if (!mounted || _closing) return;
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
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
      );
    } catch (_) {
      if (!mounted || _closing) return;
      setState(() {
        _isListening = false;
        _transcript = '';
        _soundLevel = 0.0;
      });
      _showSpeechSnack(_speechUnavailableText());
    }
  }

  Future<void> _stopListening({bool submit = true}) async {
    if (!_isListening && _transcript.trim().isEmpty) return;
    final finalText = _transcript.trim();
    if (_speechReady) {
      await _speech.stop();
    }
    if (!mounted || _closing) return;
    setState(() {
      _isListening = false;
      _transcript = '';
      _soundLevel = 0.0;
    });
    if (submit && finalText.isNotEmpty) {
      _submit(finalText);
    }
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (!mounted || _closing) return;
    setState(() {
      _isListening = true;
      _transcript = result.recognizedWords;
    });
    if (result.finalResult) {
      unawaited(_stopListening(submit: true));
    }
  }

  void _onSoundLevelChange(double level) {
    if (!mounted || _closing) return;
    final normalized = (level + 50) / 50;
    setState(() {
      _soundLevel = normalized.clamp(0.0, 1.0);
    });
  }

  void _onSpeechStatus(String status) {
    if (!mounted || _closing) return;
    if (status == 'done' || status == 'notListening') {
      if (_isListening) {
        unawaited(_stopListening(submit: true));
      }
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    if (!mounted || _closing) return;
    setState(() {
      _isListening = false;
    });
    _showSpeechSnack(_speechErrorText());
  }

  String _inputHint() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Ecrivez votre question...';
      case SezaAiLanguage.ht:
        return 'Ekri kestyon ou...';
      case SezaAiLanguage.en:
        return 'Type your question...';
    }
  }

  String _assistantTagline() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Posez vos questions sur votre POS.';
      case SezaAiLanguage.ht:
        return 'Poze kesyon sou POS ou.';
      case SezaAiLanguage.en:
        return 'Ask about your POS.';
    }
  }

  String _assistantStatus() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Agent virtuel en service!';
      case SezaAiLanguage.ht:
        return 'Ajan Vityel nan sevis!';
      case SezaAiLanguage.en:
        return 'Virtual agent online';
    }
  }

  String _listeningLabel() {
    if (_assistantLoading) {
      switch (_language) {
        case SezaAiLanguage.fr:
          return 'Assistant en traitement...';
        case SezaAiLanguage.ht:
          return 'Asistan an ap trete...';
        case SezaAiLanguage.en:
          return 'Assistant processing...';
      }
    }
    if (_isListening) {
      switch (_language) {
        case SezaAiLanguage.fr:
          return 'Je suis a l\'ecoute...';
        case SezaAiLanguage.ht:
          return 'M ap koute...';
        case SezaAiLanguage.en:
          return 'Listening...';
      }
    }

    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Appuyez sur le micro pour parler.';
      case SezaAiLanguage.ht:
        return 'Peze mikwo a pou pale.';
      case SezaAiLanguage.en:
        return 'Tap the mic to speak.';
    }
  }

  String _assistantThinkingLabel() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Analyse en cours...';
      case SezaAiLanguage.ht:
        return 'M ap kalkile...';
      case SezaAiLanguage.en:
        return 'Analyzing...';
    }
  }

  String _sayPrefix() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Dites';
      case SezaAiLanguage.ht:
        return 'Pale konnen a';
      case SezaAiLanguage.en:
        return 'Say';
    }
  }

  String _sayExample() {
    if (_suggestions.isEmpty) return '';
    return _suggestions.first;
  }

  String _dailySalesSubtitle() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Resume en cours de mise a jour.';
      case SezaAiLanguage.ht:
        return 'Rezime a ap mete ajou.';
      case SezaAiLanguage.en:
        return 'Summary updating.';
    }
  }

  String _insightLabel() {
    switch (_language) {
      case SezaAiLanguage.fr:
        return 'Insight du service';
      case SezaAiLanguage.ht:
        return 'Insight sevis la';
      case SezaAiLanguage.en:
        return 'Service insight';
    }
  }

  Widget _availabilityChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF111827)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF1F2A44)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.45),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: Color(0xFF22C55E),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _assistantStatus(),
            style: const TextStyle(
              color: ServiceMenuScreen.ink,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _languageBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF2B3A55)),
      ),
      child: Text(
        _language.shortLabel,
        style: const TextStyle(
          color: ServiceMenuScreen.ink,
          fontWeight: FontWeight.w900,
          fontSize: 11,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _dailyInsightCard() {
    final insight = widget.assistant.insightFor(_language).trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3B1D12), Color(0xFF2A140D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF5B2B17)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF97316).withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF97316).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFF59E0B)),
            ),
            child: const Icon(
              Icons.insights_rounded,
              color: Color(0xFFF59E0B),
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _insightLabel(),
                  style: const TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  insight.isEmpty ? _dailySalesSubtitle() : insight,
                  style: const TextStyle(
                    color: ServiceMenuScreen.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0B1220),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF25304A)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.keyboard_rounded,
            color: ServiceMenuScreen.muted,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _inputFocusNode,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.send,
              style: const TextStyle(
                color: ServiceMenuScreen.ink,
                fontWeight: FontWeight.w700,
              ),
              onSubmitted: (_) {
                if (_assistantLoading) return;
                unawaited(_submit());
              },
              decoration: InputDecoration.collapsed(hintText: _inputHint()),
            ),
          ),
          IconButton(
            onPressed: (_closing || _assistantLoading)
                ? null
                : () => unawaited(_submit()),
            icon: const Icon(Icons.send_rounded),
            color: ServiceMenuScreen.moncashOrange,
          ),
        ],
      ),
    );
  }

  String _latestAssistantMessage() {
    for (var i = _messages.length - 1; i >= 0; i--) {
      final message = _messages[i];
      if (message.role == SezaAiChatRole.assistant) return message.text;
    }
    return widget.assistant.welcomeFor(_language);
  }

  void _handleMicPress() {
    if (_closing || _assistantLoading) return;
    if (_isListening) {
      unawaited(_stopListening(submit: true));
      return;
    }
    if (_controller.text.trim().isNotEmpty) {
      unawaited(_submit());
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(_startListening());
  }

  void _selectLanguage(SezaAiLanguage language) {
    if (_closing || _language == language) return;
    if (_isListening) {
      unawaited(_stopListening(submit: false));
    }
    final previousWelcome = widget.assistant.welcomeFor(_language);
    final nextWelcome = widget.assistant.welcomeFor(language);
    setState(() {
      _language = language;
      _suggestions
        ..clear()
        ..addAll(widget.assistant.quickPromptsFor(language));
      if (_messages.length == 1 &&
          _messages.first.role == SezaAiChatRole.assistant &&
          _messages.first.text == previousWelcome) {
        _messages[0] = SezaAiChatMessage(
          role: SezaAiChatRole.assistant,
          text: nextWelcome,
          createdAt: _messages.first.createdAt,
        );
      }
    });
    unawaited(_refreshSpeechLocale());
  }

  Widget _statusCard() {
    final response = _assistantLoading
        ? _assistantThinkingLabel()
        : _transcript.trim().isNotEmpty
        ? _transcript.trim()
        : _latestAssistantMessage();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [const Color(0xFF121B31), const Color(0xFF1A2744)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF2A3858)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B1220).withValues(alpha: 0.5),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.graphic_eq_rounded,
                size: 18,
                color: Color(0xFF60A5FA),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _listeningLabel(),
                  style: const TextStyle(
                    color: ServiceMenuScreen.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              _languageBadge(),
            ],
          ),
          const SizedBox(height: 6),
          _Waveform(active: _isListening, level: _soundLevel),
          const SizedBox(height: 10),
          Text(
            response,
            style: const TextStyle(
              color: ServiceMenuScreen.muted,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActions(List<String> actions) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var i = 0; i < actions.length; i++)
              SizedBox(
                width: width,
                child: _quickActionCard(
                  label: actions[i],
                  icon: _quickActionIcons[i % _quickActionIcons.length],
                  onTap: (_closing || _assistantLoading)
                      ? null
                      : () => unawaited(_submit(actions[i])),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _quickActionCard({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF121B33), Color(0xFF0E1628)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A3858)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0B1220).withValues(alpha: 0.55),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1F2A44), Color(0xFF0F172A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ServiceMenuScreen.moncashOrange),
              ),
              child: Icon(
                icon,
                color: ServiceMenuScreen.moncashOrange,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ServiceMenuScreen.ink,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bigMicButton() {
    final ringOpacity = _isListening ? 0.3 : 0.0;

    return InkWell(
      onTap: _closing ? null : _handleMicPress,
      borderRadius: BorderRadius.circular(999),
      child: Ink(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFFFBBF24), Color(0xFFF97316)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF97316).withValues(alpha: 0.4),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: _isListening ? 72 : 0,
              height: _isListening ? 72 : 0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.transparent,
                border: Border.all(
                  color: const Color(0xFFFBBF24).withValues(alpha: ringOpacity),
                  width: 2,
                ),
              ),
            ),
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0B1220),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.6),
                  width: 1.4,
                ),
              ),
            ),
            Icon(
              _isListening ? Icons.stop_rounded : Icons.mic_rounded,
              color: const Color(0xFFFBBF24),
              size: 34,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0;
    final quickActions = _suggestions.take(4).toList(growable: false);
    final sayExample = _sayExample();

    final content = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.vertical(
          top: widget.fullScreen ? Radius.zero : const Radius.circular(24),
        ),
        gradient: const LinearGradient(
          colors: [Color(0xFF0B1220), Color(0xFF101828), Color(0xFF161D33)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFF1F2A44)),
      ),
      child: SafeArea(
        top: widget.fullScreen,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 12, 14, 14 + keyboardInset),
          child: Column(
            children: [
              if (!widget.fullScreen) ...[
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: ServiceMenuScreen.stroke,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFBBF24), Color(0xFFF97316)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: CircleAvatar(
                        backgroundColor: const Color(0xFF0F172A),
                        backgroundImage: const AssetImage(
                          _agentAvatarAsset,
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
                          'Seza',
                          style: const TextStyle(
                            color: ServiceMenuScreen.moncashOrange,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _assistantTagline(),
                          style: const TextStyle(
                            color: ServiceMenuScreen.muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _close,
                    icon: Icon(
                      widget.fullScreen
                          ? Icons.arrow_back_rounded
                          : Icons.close_rounded,
                      color: ServiceMenuScreen.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _availabilityChip(),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: SezaAiLanguage.sezaSupportOrder
                        .map(
                          (language) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(language.label),
                              selected: _language == language,
                              labelStyle: TextStyle(
                                color: _language == language
                                    ? Colors.white
                                    : ServiceMenuScreen.ink,
                                fontWeight: FontWeight.w700,
                              ),
                              selectedColor: ServiceMenuScreen.moncashOrange,
                              backgroundColor: const Color(0xFF0F172A),
                              side: const BorderSide(
                                color: ServiceMenuScreen.stroke,
                              ),
                              onSelected: (_) => _selectLanguage(language),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _statusCard(),
                      const SizedBox(height: 12),
                      if (quickActions.isNotEmpty) _quickActions(quickActions),
                      if (quickActions.isNotEmpty) const SizedBox(height: 12),
                      _dailyInsightCard(),
                    ],
                  ),
                ),
              ),
              if (sayExample.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${_sayPrefix()}: "$sayExample"',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ServiceMenuScreen.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              _inputBar(),
              const SizedBox(height: 12),
              Center(child: _bigMicButton()),
            ],
          ),
        ),
      ),
    );

    if (widget.fullScreen) {
      return SizedBox.expand(child: content);
    }

    return FractionallySizedBox(heightFactor: 0.95, child: content);
  }
}

class _ServiceInsightScreen extends StatelessWidget {
  const _ServiceInsightScreen({
    required this.serviceKey,
    required this.accentColor,
    required this.language,
    required this.insight,
  });

  final String serviceKey;
  final Color accentColor;
  final SezaAiLanguage language;
  final String insight;

  static const Color _bg = Color(0xFF0B1120);
  static const Color _card = Color(0xFF121A2B);
  static const Color _stroke = Color(0xFF1E293B);
  static const Color _ink = Color(0xFFE2E8F0);
  static const Color _muted = Color(0xFF94A3B8);

  @override
  Widget build(BuildContext context) {
    final serviceName = _serviceDisplayName(serviceKey);
    final title = _serviceInsightTitle(language);

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Positioned.fill(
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
                        color: accentColor.withValues(alpha: 0.14),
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
                        color: accentColor.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.arrow_back, color: accentColor),
                      ),
                      Expanded(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 300),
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
                              style: const TextStyle(
                                color: _ink,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                              children: [
                                const TextSpan(text: 'XSeza '),
                                TextSpan(
                                  text: '---> ',
                                  style: const TextStyle(
                                    color: _muted,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                TextSpan(
                                  text: serviceName,
                                  style: TextStyle(
                                    color: accentColor,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _stroke),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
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
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: const TextStyle(
                                        color: _ink,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      serviceName,
                                      style: const TextStyle(
                                        color: _muted,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            insight,
                            style: const TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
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
        ],
      ),
    );
  }
}

class _Waveform extends StatefulWidget {
  const _Waveform({required this.active, required this.level});

  final bool active;
  final double level;

  @override
  State<_Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<_Waveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _Waveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          return CustomPaint(
            painter: _WaveformPainter(
              phase: t,
              active: widget.active,
              level: widget.level,
            ),
          );
        },
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.phase,
    required this.active,
    required this.level,
  });

  final double phase;
  final bool active;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = active ? 1.0 : 0.45;
    final gradient = LinearGradient(
      colors: [
        const Color(0xFF22D3EE).withValues(alpha: alpha),
        const Color(0xFF38BDF8).withValues(alpha: alpha),
        const Color(0xFF7DD3FC).withValues(alpha: alpha),
        const Color(0xFFFBBF24).withValues(alpha: alpha),
        const Color(0xFFF97316).withValues(alpha: alpha),
      ],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final glowPaint = Paint()
      ..color = const Color(0xFF22D3EE).withValues(alpha: active ? 0.35 : 0.16)
      ..strokeWidth = 9
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final mainPaint = Paint()
      ..shader = gradient
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: active ? 0.6 : 0.3)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final midY = size.height / 2;
    final baseAmplitude = active ? size.height * 0.32 : size.height * 0.16;
    final dynamicBoost = active ? size.height * 0.36 * level : 0.0;
    final amplitude = baseAmplitude + dynamicBoost;
    final phaseOffset = phase * math.pi * 2;
    final freq1 = math.pi * 2 / (size.width * 0.75);
    final freq2 = math.pi * 2 / (size.width * 0.33);
    const step = 2.0;

    final path = Path();
    for (double x = 0; x <= size.width; x += step) {
      final t1 = x * freq1 + phaseOffset;
      final t2 = x * freq2 + phaseOffset * 1.3;
      var wave = (math.sin(t1) * 0.6 + math.sin(t2) * 0.4);
      if (wave < 0) {
        wave *= 1.85; // deeper dips
      }
      final y = midY + wave * amplitude * 0.6;
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: active ? 0.35 : 0.16)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, mainPaint);
    canvas.drawPath(path, highlightPaint);
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.active != active ||
        oldDelegate.level != level;
  }
}
