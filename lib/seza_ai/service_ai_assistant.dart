import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:seza_pos/config/seza_backend_config.dart';
import 'package:seza_pos/seza_ai/ai_language.dart';

enum SezaAiServiceModule {
  services,
  moncash,
  sezapay,
  topup,
  esim,
  carnetPlus,
  transfer,
  boutik,
  natcash,
  sogebank,
  unibank,
}

enum SezaAiChatRole { user, assistant }

enum SezaAiIntent { dailySummary, lastError, lowFloat, topup }

class SezaAiIntentMatch {
  final SezaAiIntent intent;
  final double? amountHTG;
  final String? operatorName;

  const SezaAiIntentMatch({
    required this.intent,
    this.amountHTG,
    this.operatorName,
  });
}

class SezaAiChatMessage {
  final SezaAiChatRole role;
  final String text;
  final DateTime createdAt;

  const SezaAiChatMessage({
    required this.role,
    required this.text,
    required this.createdAt,
  });
}

class SezaAiReply {
  final String answer;
  final List<String> followUps;
  final SezaAiLanguage language;

  const SezaAiReply({
    required this.answer,
    required this.followUps,
    required this.language,
  });
}

class _SezaAiServiceProfile {
  final SezaAiServiceModule module;
  final String key;
  final String title;
  final String subtitle;
  final String insight;
  final String welcome;
  final String overview;
  final String startGuide;
  final String? walletGuide;
  final String? historyGuide;
  final String? profileGuide;
  final String troubleshooting;
  final List<String> quickPrompts;

  const _SezaAiServiceProfile({
    required this.module,
    required this.key,
    required this.title,
    required this.subtitle,
    required this.insight,
    required this.welcome,
    required this.overview,
    required this.startGuide,
    required this.walletGuide,
    required this.historyGuide,
    required this.profileGuide,
    required this.troubleshooting,
    required this.quickPrompts,
  });
}

class _SezaAiLocalizedProfile {
  final String title;
  final String subtitle;
  final String insight;
  final String welcome;
  final String overview;
  final String startGuide;
  final String? walletGuide;
  final String? historyGuide;
  final String? profileGuide;
  final String troubleshooting;
  final List<String> quickPrompts;

  const _SezaAiLocalizedProfile({
    required this.title,
    required this.subtitle,
    required this.insight,
    required this.welcome,
    required this.overview,
    required this.startGuide,
    required this.walletGuide,
    required this.historyGuide,
    required this.profileGuide,
    required this.troubleshooting,
    required this.quickPrompts,
  });

  factory _SezaAiLocalizedProfile.fromEnglish(_SezaAiServiceProfile profile) {
    return _SezaAiLocalizedProfile(
      title: profile.title,
      subtitle: profile.subtitle,
      insight: profile.insight,
      welcome: profile.welcome,
      overview: profile.overview,
      startGuide: profile.startGuide,
      walletGuide: profile.walletGuide,
      historyGuide: profile.historyGuide,
      profileGuide: profile.profileGuide,
      troubleshooting: profile.troubleshooting,
      quickPrompts: List<String>.from(profile.quickPrompts),
    );
  }
}

class SezaServiceAiAssistant {
  const SezaServiceAiAssistant._(this._profile);

  final _SezaAiServiceProfile _profile;

  static const String _aiBase = String.fromEnvironment(
    'SEZA_AI_BASE_URL',
    defaultValue: SezaBackendConfig.apiBase,
  );
  static const String _dailySummaryPath = String.fromEnvironment(
    'SEZA_AI_DAILY_SUMMARY_PATH',
    defaultValue: '/api/ai/daily-summary',
  );
  static const String _lastErrorPath = String.fromEnvironment(
    'SEZA_AI_LAST_ERROR_PATH',
    defaultValue: '/api/ai/last-error',
  );
  static const String _lowFloatPath = String.fromEnvironment(
    'SEZA_AI_LOW_FLOAT_PATH',
    defaultValue: '/api/ai/low-float',
  );

  static SezaServiceAiAssistant forKey(String key) {
    return SezaServiceAiAssistant._(_profileForKey(key));
  }

  static _SezaAiServiceProfile _profileForKey(String key) {
    switch (key.trim().toLowerCase()) {
      case 'moncash':
        return _profiles[SezaAiServiceModule.moncash]!;
      case 'sezapay':
        return _profiles[SezaAiServiceModule.sezapay]!;
      case 'topup':
        return _profiles[SezaAiServiceModule.topup]!;
      case 'esim':
        return _profiles[SezaAiServiceModule.esim]!;
      case 'carnetplus':
        return _profiles[SezaAiServiceModule.carnetPlus]!;
      case 'transfert':
      case 'transfer':
      case 'ria':
        return _profiles[SezaAiServiceModule.transfer]!;
      case 'boutik':
        return _profiles[SezaAiServiceModule.boutik]!;
      case 'natcash':
        return _profiles[SezaAiServiceModule.natcash]!;
      case 'sogebank':
        return _profiles[SezaAiServiceModule.sogebank]!;
      case 'unibank':
        return _profiles[SezaAiServiceModule.unibank]!;
      case 'services':
      default:
        return _profiles[SezaAiServiceModule.services]!;
    }
  }

  String get title => titleFor(SezaAiLanguage.en);
  String get subtitle => subtitleFor(SezaAiLanguage.en);
  String get insight => insightFor(SezaAiLanguage.en);
  String get welcome => welcomeFor(SezaAiLanguage.en);
  List<String> get quickPrompts => quickPromptsFor(SezaAiLanguage.en);

  String titleFor(SezaAiLanguage language) => _localizedProfile(language).title;

  String subtitleFor(SezaAiLanguage language) =>
      _localizedProfile(language).subtitle;

  String insightFor(SezaAiLanguage language) =>
      _localizedProfile(language).insight;

  String welcomeFor(SezaAiLanguage language) =>
      _localizedProfile(language).welcome;

  List<String> quickPromptsFor(SezaAiLanguage language) =>
      _localizedProfile(language).quickPrompts;

  Future<SezaAiReply> ask(
    String question, {
    SezaAiLanguage? fallbackLanguage,
    String? resellerId,
  }) {
    return _askRemoteOrLocal(
      question,
      fallbackLanguage: fallbackLanguage,
      resellerId: resellerId,
    );
  }

  Future<SezaAiReply> _askRemoteOrLocal(
    String question, {
    SezaAiLanguage? fallbackLanguage,
    String? resellerId,
  }) async {
    final clean = question.trim();
    final normalized = _normalizeText(clean);
    final language = _detectLanguage(
      normalized,
      fallbackLanguage: fallbackLanguage,
    );
    final intent = _matchIntent(normalized);

    if (intent == null) {
      return _localAnswer(clean, language: language);
    }

    try {
      switch (intent.intent) {
        case SezaAiIntent.dailySummary:
          final summary = await _fetchDailySummary(resellerId: resellerId);
          if (summary != null) {
            return _dailySummaryReply(summary, language: language);
          }
          break;
        case SezaAiIntent.lastError:
          final lastError = await _fetchLastError(resellerId: resellerId);
          if (lastError != null) {
            return _lastErrorReply(lastError, language: language);
          }
          break;
        case SezaAiIntent.lowFloat:
          final lowFloat = await _fetchLowFloat(resellerId: resellerId);
          if (lowFloat != null) {
            return _lowFloatReply(lowFloat, language: language);
          }
          break;
        case SezaAiIntent.topup:
          return _topupReply(intent, language: language);
      }
    } catch (_) {}

    return _localAnswer(clean, language: language);
  }

  SezaAiReply _localAnswer(
    String question, {
    required SezaAiLanguage language,
  }) {
    final lower = question.trim().toLowerCase();
    final localized = _localizedProfile(language);
    String answer;

    if (_asksStart(lower)) {
      answer = localized.startGuide;
    } else if (_asksWallet(lower) && localized.walletGuide != null) {
      answer = localized.walletGuide!;
    } else if (_asksHistory(lower) && localized.historyGuide != null) {
      answer = localized.historyGuide!;
    } else if (_asksProfile(lower) && localized.profileGuide != null) {
      answer = localized.profileGuide!;
    } else if (_asksFailure(lower)) {
      answer = localized.troubleshooting;
    } else if (_asksOverview(lower)) {
      answer = localized.overview;
    } else {
      answer =
          '${localized.overview} ${_nextStepLabel(language)} ${localized.startGuide}';
    }

    return SezaAiReply(
      answer: answer,
      followUps: localized.quickPrompts.take(3).toList(growable: false),
      language: language,
    );
  }

  Future<Map<String, dynamic>?> _fetchDailySummary({String? resellerId}) async {
    final uri = _buildAiUri(_dailySummaryPath, resellerId: resellerId);
    if (uri == null) return null;
    final decoded = await _getJson(uri);
    if (decoded == null || decoded['ok'] != true) return null;
    final summary = decoded['summary'];
    return summary is Map ? summary.cast<String, dynamic>() : null;
  }

  Future<Map<String, dynamic>?> _fetchLastError({String? resellerId}) async {
    final uri = _buildAiUri(_lastErrorPath, resellerId: resellerId);
    if (uri == null) return null;
    final decoded = await _getJson(uri);
    if (decoded == null || decoded['ok'] != true) return null;
    final lastError = decoded['lastError'];
    return lastError is Map ? lastError.cast<String, dynamic>() : null;
  }

  Future<Map<String, dynamic>?> _fetchLowFloat({String? resellerId}) async {
    final uri = _buildAiUri(_lowFloatPath, resellerId: resellerId);
    if (uri == null) return null;
    final decoded = await _getJson(uri);
    if (decoded == null || decoded['ok'] != true) return null;
    return decoded.cast<String, dynamic>();
  }

  Uri? _buildAiUri(String path, {String? resellerId}) {
    if (_aiBase.trim().isEmpty) return null;
    final base = Uri.parse(_aiBase);
    final params = <String, String>{'service': _profile.key};
    if (resellerId != null && resellerId.trim().isNotEmpty) {
      params['resellerId'] = resellerId.trim();
    }
    return base.resolve(path).replace(queryParameters: params);
  }

  Future<Map<String, dynamic>?> _getJson(Uri uri) async {
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }
    final decoded = _tryDecodeJsonMap(response.body);
    if (decoded == null) return null;
    return decoded.cast<String, dynamic>();
  }

  SezaAiReply _dailySummaryReply(
    Map<String, dynamic> summary, {
    required SezaAiLanguage language,
  }) {
    final total = _asNum(summary['totalHTG']);
    final count = _asNum(summary['txCount']);
    final topCategory = _asString(summary['topCategory']);
    final topTotal = _asNum(summary['topCategoryTotalHTG']);
    final totalLabel = _formatHTG(total);
    final topTotalLabel = _formatHTG(topTotal);

    String answer;
    if (total <= 0) {
      switch (language) {
        case SezaAiLanguage.fr:
          answer = "Aucune vente enregistrée aujourd'hui.";
          break;
        case SezaAiLanguage.ht:
          answer = 'Pa gen vant ki anrejistre jodi a.';
          break;
        case SezaAiLanguage.en:
          answer = 'No sales recorded today.';
          break;
      }
    } else {
      final txLabel = count > 0 ? count.toStringAsFixed(0) : '--';
      final topLine = topCategory.isEmpty
          ? ''
          : _topCategoryLine(language, topCategory, topTotalLabel);
      switch (language) {
        case SezaAiLanguage.fr:
          answer =
              "Vous avez vendu $totalLabel HTG aujourd'hui sur $txLabel transactions.$topLine";
          break;
        case SezaAiLanguage.ht:
          answer =
              "Ou vann $totalLabel HTG jodi a nan $txLabel tranzaksyon.$topLine";
          break;
        case SezaAiLanguage.en:
          answer =
              "You sold $totalLabel HTG today across $txLabel transactions.$topLine";
          break;
      }
    }

    return SezaAiReply(
      answer: answer,
      followUps: _localizedProfile(
        language,
      ).quickPrompts.take(3).toList(growable: false),
      language: language,
    );
  }

  SezaAiReply _lastErrorReply(
    Map<String, dynamic> lastError, {
    required SezaAiLanguage language,
  }) {
    final reason = _asString(lastError['reason']);
    final code = _asString(lastError['code']);
    final txId = _asString(lastError['txId']);
    final occurredAt = _asString(lastError['occurredAt']);
    final fallbackReason = reason.isEmpty ? _fallbackReason(language) : reason;
    final suffix = txId.isEmpty
        ? ''
        : language == SezaAiLanguage.en
        ? ' Tx: $txId.'
        : language == SezaAiLanguage.fr
        ? ' Tx: $txId.'
        : ' Tranzaksyon: $txId.';
    final timeSuffix = occurredAt.isEmpty
        ? ''
        : language == SezaAiLanguage.en
        ? ' Time: $occurredAt.'
        : language == SezaAiLanguage.fr
        ? ' Heure: $occurredAt.'
        : ' Lè: $occurredAt.';
    String answer;
    switch (language) {
      case SezaAiLanguage.fr:
        answer =
            'Dernière erreur: $fallbackReason.${code.isEmpty ? '' : ' Code: $code.'}$suffix$timeSuffix';
        break;
      case SezaAiLanguage.ht:
        answer =
            'Dènye erè: $fallbackReason.${code.isEmpty ? '' : ' Kòd: $code.'}$suffix$timeSuffix';
        break;
      case SezaAiLanguage.en:
        answer =
            'Last error: $fallbackReason.${code.isEmpty ? '' : ' Code: $code.'}$suffix$timeSuffix';
        break;
    }
    return SezaAiReply(
      answer: answer,
      followUps: _localizedProfile(
        language,
      ).quickPrompts.take(3).toList(growable: false),
      language: language,
    );
  }

  SezaAiReply _lowFloatReply(
    Map<String, dynamic> payload, {
    required SezaAiLanguage language,
  }) {
    final low = payload['low'] == true;
    final balance = _asNum(payload['currentBalanceHTG']);
    final threshold = _asNum(payload['thresholdHTG']);
    final suggested = _asNum(payload['suggestedTopupHTG']);
    final provider = _asString(payload['provider']);
    final balanceLabel = _formatHTG(balance);
    final thresholdLabel = _formatHTG(threshold);
    final suggestedLabel = _formatHTG(suggested);

    String answer;
    if (low) {
      switch (language) {
        case SezaAiLanguage.fr:
          answer =
              'Alerte: votre float ${provider.isEmpty ? '' : '$provider '}est bas ($balanceLabel HTG). Seuil $thresholdLabel HTG. Top-up suggéré: $suggestedLabel HTG.';
          break;
        case SezaAiLanguage.ht:
          answer =
              'Alèt: flo ou ${provider.isEmpty ? '' : '$provider '}ba ($balanceLabel HTG). Limit $thresholdLabel HTG. Rekòmande topup: $suggestedLabel HTG.';
          break;
        case SezaAiLanguage.en:
          answer =
              'Alert: your ${provider.isEmpty ? '' : '$provider '}float is low ($balanceLabel HTG). Threshold $thresholdLabel HTG. Suggested top-up: $suggestedLabel HTG.';
          break;
      }
    } else {
      switch (language) {
        case SezaAiLanguage.fr:
          answer =
              'Float OK: ${provider.isEmpty ? '' : '$provider '}balance $balanceLabel HTG.';
          break;
        case SezaAiLanguage.ht:
          answer =
              'Flo OK: ${provider.isEmpty ? '' : '$provider '}balans $balanceLabel HTG.';
          break;
        case SezaAiLanguage.en:
          answer =
              'Float OK: ${provider.isEmpty ? '' : '$provider '}balance $balanceLabel HTG.';
          break;
      }
    }

    return SezaAiReply(
      answer: answer,
      followUps: _localizedProfile(
        language,
      ).quickPrompts.take(3).toList(growable: false),
      language: language,
    );
  }

  SezaAiReply _topupReply(
    SezaAiIntentMatch intent, {
    required SezaAiLanguage language,
  }) {
    final amount = intent.amountHTG != null
        ? _formatHTG(intent.amountHTG!)
        : '--';
    final operator = intent.operatorName ?? '';
    String answer;
    if (intent.amountHTG == null) {
      switch (language) {
        case SezaAiLanguage.fr:
          answer = 'Dites le montant, par ex: "Recharger 200 Digicel".';
          break;
        case SezaAiLanguage.ht:
          answer = 'Di kantite a, eg: "Rechaj 200 Digicel".';
          break;
        case SezaAiLanguage.en:
          answer = 'Say the amount, e.g. "Top up 200 Digicel".';
          break;
      }
    } else {
      switch (language) {
        case SezaAiLanguage.fr:
          answer =
              'Pour recharger ${operator.isEmpty ? '' : '$operator '}$amount HTG, ouvrez le module Topup et confirmez.';
          break;
        case SezaAiLanguage.ht:
          answer =
              'Pou rechaj ${operator.isEmpty ? '' : '$operator '}$amount HTG, ouvri Topup epi konfime.';
          break;
        case SezaAiLanguage.en:
          answer =
              'To top up ${operator.isEmpty ? '' : '$operator '}$amount HTG, open Topup and confirm.';
          break;
      }
    }
    return SezaAiReply(
      answer: answer,
      followUps: _localizedProfile(
        language,
      ).quickPrompts.take(3).toList(growable: false),
      language: language,
    );
  }

  SezaAiIntentMatch? _matchIntent(String question) {
    final q = _normalizeText(question);
    final hasToday = RegExp(r'\b(jodi|jodia|jodi a|today|auj)\b').hasMatch(q);
    final hasSales = RegExp(r'\b(vant|lavant|vann|revni|sales)\b').hasMatch(q);
    if ((hasToday && hasSales) || q.contains('konbyen mwen vann')) {
      return const SezaAiIntentMatch(intent: SezaAiIntent.dailySummary);
    }

    final hasLast = RegExp(r'\b(denye|d[eè]nye|last)\b').hasMatch(q);
    final hasError = RegExp(r'\b(er[eè]|error|echwe|failed)\b').hasMatch(q);
    if (hasLast && hasError) {
      return const SezaAiIntentMatch(intent: SezaAiIntent.lastError);
    }

    if (RegExp(r'\b(balans|balance|solde|float|flo)\b').hasMatch(q)) {
      return const SezaAiIntentMatch(intent: SezaAiIntent.lowFloat);
    }

    if (RegExp(r'\b(rechaj|recharge|topup)\b').hasMatch(q)) {
      final amount = _extractAmount(q);
      final operator = _extractOperator(q);
      return SezaAiIntentMatch(
        intent: SezaAiIntent.topup,
        amountHTG: amount,
        operatorName: operator,
      );
    }

    return null;
  }

  String _normalizeText(String text) {
    var out = text.toLowerCase();
    const repl = {
      'à': 'a',
      'á': 'a',
      'â': 'a',
      'ä': 'a',
      'è': 'e',
      'é': 'e',
      'ê': 'e',
      'ë': 'e',
      'ì': 'i',
      'í': 'i',
      'î': 'i',
      'ï': 'i',
      'ò': 'o',
      'ó': 'o',
      'ô': 'o',
      'ö': 'o',
      'ù': 'u',
      'ú': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      '’': "'",
    };
    repl.forEach((key, value) {
      out = out.replaceAll(key, value);
    });
    return out;
  }

  double? _extractAmount(String text) {
    final match = RegExp(r'(\d{2,7})').firstMatch(text);
    if (match == null) return null;
    return double.tryParse(match.group(1) ?? '');
  }

  String? _extractOperator(String text) {
    if (text.contains('digicel')) return 'Digicel';
    if (text.contains('natcom')) return 'Natcom';
    if (text.contains('moncash')) return 'MonCash';
    return null;
  }

  num _asNum(dynamic value) {
    if (value is num) return value;
    if (value is String) {
      return num.tryParse(value) ?? 0;
    }
    return 0;
  }

  String _asString(dynamic value) {
    return value == null ? '' : value.toString().trim();
  }

  String _formatHTG(num value) {
    if (!value.isFinite) return '--';
    final v = value.toDouble();
    final decimals = v % 1 == 0 ? 0 : 2;
    return v.toStringAsFixed(decimals);
  }

  String _topCategoryLine(
    SezaAiLanguage language,
    String category,
    String amount,
  ) {
    switch (language) {
      case SezaAiLanguage.fr:
        return ' Catégorie principale: $category ($amount HTG).';
      case SezaAiLanguage.ht:
        return ' Pi gwo kategori: $category ($amount HTG).';
      case SezaAiLanguage.en:
        return ' Top category: $category ($amount HTG).';
    }
  }

  String _fallbackReason(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Impossible de récupérer la raison.';
      case SezaAiLanguage.ht:
        return 'Pa ka jwenn rezon an.';
      case SezaAiLanguage.en:
        return 'Unable to fetch the reason.';
    }
  }

  Map<String, dynamic>? _tryDecodeJsonMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  bool _asksOverview(String lower) {
    return _containsAny(lower, const <String>[
      'what is',
      'what can',
      'help',
      'bonjour',
      'bonjou',
      'aide',
      'overview',
      'about',
      'explique',
      'comment ca marche',
      'ki sa',
      'sa se',
      'service',
    ]);
  }

  bool _asksStart(String lower) {
    return _containsAny(lower, const <String>[
      'start',
      'begin',
      'how do i',
      'how to',
      'setup',
      'commencer',
      'debut',
      'kijan',
      'ki jan',
      'ouvrir',
      'open',
      'use',
      'utiliser',
      'komanse',
      'komanse',
    ]);
  }

  bool _asksWallet(String lower) {
    return _containsAny(lower, const <String>[
      'wallet',
      'balance',
      'fund',
      'add money',
      'deposit',
      'recharge',
      'cashout',
      'withdraw',
      'payout',
      'moncash',
      'zelle',
      'solde',
      'depot',
      'versement',
      'lajan',
    ]);
  }

  bool _asksHistory(String lower) {
    return _containsAny(lower, const <String>[
      'history',
      'transaction',
      'transactions',
      'report',
      'historique',
      'ledger',
      'reconciliation',
      'logs',
      'rekonsilyasyon',
      'istwa',
    ]);
  }

  bool _asksProfile(String lower) {
    return _containsAny(lower, const <String>[
      'profile',
      'account',
      'login',
      'session',
      'agent',
      'reseller',
      'compte',
      'kont',
    ]);
  }

  bool _asksFailure(String lower) {
    return _containsAny(lower, const <String>[
      'failed',
      'fail',
      'problem',
      'error',
      'issue',
      'why',
      'not working',
      'pourquoi',
      'erreur',
      'pwoblem',
      'sa pa mache',
      'blok',
    ]);
  }

  SezaAiLanguage _detectLanguage(
    String lower, {
    SezaAiLanguage? fallbackLanguage,
  }) {
    if (fallbackLanguage != null) return fallbackLanguage;
    if (_containsAny(lower, const <String>[
      'bonjou',
      'kijan',
      'ki jan',
      'kisa',
      'ki sa',
      'lajan',
      'solde',
      'istwa',
      'peman',
      'kont',
      'rekonsilyasyon',
      'restoke',
      'pwoblem',
      'poukisa',
    ])) {
      return SezaAiLanguage.ht;
    }
    if (_containsAny(lower, const <String>[
      'bonjour',
      'comment',
      'combien',
      'solde',
      'historique',
      'paiement',
      'compte',
      'pourquoi',
      'probleme',
      'rapport',
      'versement',
      'retrait',
    ])) {
      return SezaAiLanguage.fr;
    }
    return fallbackLanguage ?? SezaAiLanguage.en;
  }

  _SezaAiLocalizedProfile _localizedProfile(SezaAiLanguage language) {
    if (language == SezaAiLanguage.en) {
      return _SezaAiLocalizedProfile.fromEnglish(_profile);
    }
    final localized = _localizedProfiles[language]?[_profile.module];
    return localized ?? _SezaAiLocalizedProfile.fromEnglish(_profile);
  }

  String _nextStepLabel(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Meilleure prochaine etape :';
      case SezaAiLanguage.ht:
        return 'Pi bon pwochen etap la:';
      case SezaAiLanguage.en:
        return 'Best next step:';
    }
  }

  bool _containsAny(String source, List<String> patterns) {
    for (final pattern in patterns) {
      if (source.contains(pattern)) return true;
    }
    return false;
  }

  static const Map<SezaAiServiceModule, _SezaAiServiceProfile>
  _profiles = <SezaAiServiceModule, _SezaAiServiceProfile>{
    SezaAiServiceModule.services: _SezaAiServiceProfile(
      module: SezaAiServiceModule.services,
      key: 'services',
      title: 'XSeza AI',
      subtitle: 'Cross-service assistant',
      insight:
          'Check wallet balance and reseller permissions before opening any service flow.',
      welcome:
          'Ask me about MonCash, SezaPay, Topup, eSIM, Carnet+, Examify, Boutik, or Ria Transfer.',
      overview:
          'XSeza AI can guide you across the main service modules. Use MonCash for wallet operations, Topup for airtime and data sales, SezaPay for Zelle-linked wallet flows, eSIM for package sales, Carnet+ for deposit-book operations, Examify for teacher grading support and AI-writing flags, Boutik for retail POS, and Ria Transfer for money transfer.',
      startGuide:
          'Open the service tile you need, confirm your reseller access, and keep your wallet funded before starting live transactions.',
      walletGuide:
          'Use the Services wallet section to add money. MonCash is the current live funding path in the menu, so keep enough HTG available before using payout, topup, or cash movement flows.',
      historyGuide:
          'Each service keeps its own dashboard or workflow. MonCash and Topup focus on transaction flows, Carnet+ keeps a ledger, Examify turns a rubric and student answer into a teacher review, and Boutik includes a dedicated AI sales assistant.',
      profileGuide:
          'Use the profile action from the Services screen to review reseller information and verify which modules are enabled for the current account.',
      troubleshooting:
          'When a service fails, first check network access, wallet balance, reseller permissions, and whether the specific service is enabled for your account.',
      quickPrompts: <String>[
        'How do I fund my wallet?',
        'Which service should I use for airtime?',
        'How do I open Ria Transfer?',
      ],
    ),
    SezaAiServiceModule.moncash: _SezaAiServiceProfile(
      module: SezaAiServiceModule.moncash,
      key: 'moncash',
      title: 'XSeza AI • MonCash',
      subtitle: 'MonCash Agent Dashboard guide',
      insight:
          'Confirm available wallet balance before approving a MonCash payout.',
      welcome:
          'Ask about wallet recharge, payout flow, dashboard actions, and MonCash agent operations.',
      overview:
          'MonCash Agent Dashboard is for wallet-linked MonCash operations: recharge requests, payout status, transaction monitoring, and agent cash movement workflows.',
      startGuide:
          'Refresh the dashboard first, review your wallet balances, then open the action you need for recharge, payout, or account verification.',
      walletGuide:
          'MonCash depends on available wallet balance before you process recharges or payouts. Review balances first and confirm the correct wallet target before sending money.',
      historyGuide:
          'Use the dashboard history and recharge or cashout views to verify the latest MonCash transactions before retrying any failed operation.',
      profileGuide:
          'Open the profile action in the app bar to review the active reseller account before processing live MonCash operations.',
      troubleshooting:
          'If a MonCash action fails, check wallet balance, client account configuration, payout mode, and whether the reseller has permission for that cash flow.',
      quickPrompts: <String>[
        'How do I recharge a MonCash wallet?',
        'How do I verify a payout?',
        'Where do I check MonCash history?',
      ],
    ),
    SezaAiServiceModule.sezapay: _SezaAiServiceProfile(
      module: SezaAiServiceModule.sezapay,
      key: 'sezapay',
      title: 'XSeza AI • SezaPay',
      subtitle: 'Zelle and wallet guidance',
      insight: 'Match the deposit code and sender before releasing cash.',
      welcome:
          'Ask about Zelle confirmation, wallet balance, deposit code, and payout flow.',
      overview:
          'SezaPay helps the reseller verify incoming Zelle funding, maintain wallet balance, and manage payout coordination from the POS.',
      startGuide:
          'Refresh the screen, confirm the current wallet balance, and copy the correct deposit code or business payment details before starting a live sender flow.',
      walletGuide:
          'Use SezaPay to verify that a sender funded the wallet correctly before releasing money or completing a payout. Always confirm status before handing out cash.',
      historyGuide:
          'Review the SezaPay transaction list to check pending, paid, or completed wallet events before retrying a customer action.',
      profileGuide:
          'Use the current reseller identity and payment details shown on screen. If the wrong business info appears, refresh before sending instructions to the sender.',
      troubleshooting:
          'If SezaPay is not progressing, check the deposit code, sender status, and whether the expected amount was actually received before you continue.',
      quickPrompts: <String>[
        'How do I confirm a Zelle payment?',
        'Where is the deposit code?',
        'When should I release cash to the receiver?',
      ],
    ),
    SezaAiServiceModule.topup: _SezaAiServiceProfile(
      module: SezaAiServiceModule.topup,
      key: 'topup',
      title: 'XSeza AI • Topup',
      subtitle: 'Airtime and data sales guide',
      insight: 'Verify operator and phone format to avoid failed topups.',
      welcome:
          'Ask about topup flow, operator selection, dashboard checks, and provider troubleshooting.',
      overview:
          'Topup is the reseller POS for airtime and data sales. It handles customer number lookup, operator matching, plan selection, and transaction history.',
      startGuide:
          'Start by checking the dashboard, confirm your balance, then choose the operator or plan before sending the customer topup.',
      walletGuide:
          'Topup sales depend on available balance and provider readiness. Keep enough float before sending airtime or data packages.',
      historyGuide:
          'Use the dashboard and transaction history to confirm whether a topup was sent, failed, or is waiting for provider confirmation.',
      profileGuide:
          'Check the business profile and active reseller identity before processing customer topups, especially if multiple agent accounts share the same device.',
      troubleshooting:
          'If a topup fails, verify balance, operator match, phone number format, provider status, and whether the selected product is still available.',
      quickPrompts: <String>[
        'How do I send a topup?',
        'Why would a topup fail?',
        'Where do I check recent airtime sales?',
      ],
    ),
    SezaAiServiceModule.esim: _SezaAiServiceProfile(
      module: SezaAiServiceModule.esim,
      key: 'esim',
      title: 'XSeza AI • eSIM',
      subtitle: 'Package and activation guide',
      insight: 'Confirm destination country and plan size before checkout.',
      welcome:
          'Ask about countries, packages, installation steps, and eSIM sales flow.',
      overview:
          'Seza eSIM helps the reseller browse supported countries, load package offers, sell digital plans, and retrieve installation instructions for the customer.',
      startGuide:
          'Load the country list, select the destination, review the available packages, then complete checkout and share installation details with the customer.',
      walletGuide:
          'eSIM purchases still depend on service access and available balance, so confirm that the reseller account is funded before attempting package checkout.',
      historyGuide:
          'Refresh the package or order views to confirm whether an eSIM order succeeded and whether installation instructions are ready to share.',
      profileGuide:
          'Use the active reseller account shown in the module so the correct wallet and business identity are used for the eSIM order.',
      troubleshooting:
          'If an eSIM sale fails, refresh packages, confirm the selected country and plan, and verify that the reseller wallet and network connection are available.',
      quickPrompts: <String>[
        'How do I sell an eSIM package?',
        'Where do I get installation instructions?',
        'What should I check before checkout?',
      ],
    ),
    SezaAiServiceModule.carnetPlus: _SezaAiServiceProfile(
      module: SezaAiServiceModule.carnetPlus,
      key: 'carnetplus',
      title: 'XSeza AI • Carnet+',
      subtitle: 'Deposit-book operations guide',
      insight: 'Reconcile the ledger daily to keep cash totals accurate.',
      welcome:
          'Ask about deposits, withdrawals, account ledger, and reconciliation.',
      overview:
          'Carnet+ is the deposit-book style module for customer cash operations. It helps you record deposits, withdrawals, account balances, and daily reconciliation.',
      startGuide:
          'Refresh the dashboard, choose deposit or withdrawal, select the customer account, then confirm the amount before saving the ledger entry.',
      walletGuide:
          'Carnet+ is primarily ledger-driven, but you should still confirm that your business cash position and operational balance are correct before processing large movements.',
      historyGuide:
          'Open the ledger to review recent deposit and withdrawal entries and use reconciliation to compare today’s movement against expected totals.',
      profileGuide:
          'Check the active reseller and business name before saving operations so receipts and ledger entries reflect the correct branch identity.',
      troubleshooting:
          'If Carnet+ does not look right, refresh the snapshot, verify the customer account, and confirm whether the last ledger action was saved successfully.',
      quickPrompts: <String>[
        'How do I record a deposit?',
        'Where is the ledger?',
        'How do I verify today’s reconciliation?',
      ],
    ),
    SezaAiServiceModule.transfer: _SezaAiServiceProfile(
      module: SezaAiServiceModule.transfer,
      key: 'transfer',
      title: 'XSeza AI • Ria Transfer',
      subtitle: 'Transfer entry guide',
      insight:
          'Confirm transfer permission and cash availability before payout.',
      welcome:
          'Ask about opening the transfer flow, cash pickup, and reseller transfer readiness.',
      overview:
          'Ria Transfer opens the transfer web flow for the reseller so cash pickup and transfer operations can be handled through the connected service.',
      startGuide:
          'Open the transfer module from Services, confirm that transfer access is enabled for your account, then use the web flow to continue the transaction.',
      walletGuide:
          'Transfer operations depend more on account access than wallet funding, but keep your operational cash position ready before completing any payout.',
      historyGuide:
          'Use the transfer web flow or the related admin history to verify whether a customer transfer already exists before starting another one.',
      profileGuide:
          'Transfer access is reseller-specific. If the module is blocked, verify that the current account has transfer permission enabled.',
      troubleshooting:
          'If the transfer module fails, first verify internet connection, transfer permission for the reseller, and whether the external web flow loaded correctly.',
      quickPrompts: <String>[
        'How do I open Ria Transfer?',
        'Why is transfer access blocked?',
        'What should I verify before paying out cash?',
      ],
    ),
    SezaAiServiceModule.boutik: _SezaAiServiceProfile(
      module: SezaAiServiceModule.boutik,
      key: 'boutik',
      title: 'XSeza AI • Boutik',
      subtitle: 'Retail POS guide',
      insight: 'Use reports to spot top sellers and restock gaps early.',
      welcome:
          'Ask about cart flow, reports, receipts, and the dedicated sales AI inside Boutik.',
      overview:
          'Seza Boutik is the retail POS module for catalog sales, checkout, receipts, and merchant reporting. It already includes a dedicated Ask XSeza AI feature in its reports area.',
      startGuide:
          'Open the catalog, add products to the cart, complete checkout, then use the reports section for merchant insights and the dedicated Boutik AI assistant.',
      walletGuide:
          'Boutik focuses on retail sales instead of wallet funding, but you should still keep payment channels and operational float ready for the accepted payment methods.',
      historyGuide:
          'Use the reports and order history tabs to review sales, receipts, product movement, and AI-generated merchant insights.',
      profileGuide:
          'Verify the business name and POS identity before printing receipts or reviewing merchant reports for the current store.',
      troubleshooting:
          'If a Boutik sale or report looks wrong, check the cart, product catalog, payment method, and whether local sales history is loaded correctly.',
      quickPrompts: <String>[
        'Where is Ask XSeza AI in Boutik?',
        'How do I review sales reports?',
        'How do I complete a retail checkout?',
      ],
    ),
    SezaAiServiceModule.natcash: _SezaAiServiceProfile(
      module: SezaAiServiceModule.natcash,
      key: 'natcash',
      title: 'XSeza AI • NatCash',
      subtitle: 'Upcoming gateway guidance',
      insight: 'NatCash is upcoming; keep using MonCash to fund the wallet.',
      welcome:
          'NatCash is not live yet in this POS build, but I can explain where it will fit.',
      overview:
          'NatCash is planned as an additional wallet funding gateway in the Services experience.',
      startGuide:
          'For now, use the currently live funding options in Services. NatCash will fit into the same add-money flow once it is enabled.',
      walletGuide:
          'Until NatCash goes live, fund the wallet through the active gateway options already exposed in the Services module.',
      historyGuide:
          'There is no NatCash transaction history yet in this build because the service is still upcoming.',
      profileGuide:
          'Service availability depends on your reseller access. Once NatCash is enabled, it should appear as an active funding option.',
      troubleshooting:
          'If NatCash is missing, that is expected in the current build unless the service has been fully enabled for your account.',
      quickPrompts: <String>[
        'Is NatCash live yet?',
        'How do I fund the wallet today?',
        'Where will NatCash appear?',
      ],
    ),
    SezaAiServiceModule.sogebank: _SezaAiServiceProfile(
      module: SezaAiServiceModule.sogebank,
      key: 'sogebank',
      title: 'XSeza AI • Sogebank',
      subtitle: 'Upcoming banking service guidance',
      insight: 'Sogebank is not live yet; rely on active services for now.',
      welcome:
          'Sogebank is listed as a service option, but it is not yet a live workflow in this build.',
      overview:
          'Sogebank is reserved for a future connected banking flow inside the Services menu.',
      startGuide:
          'Until the banking flow is live, use the currently active modules such as MonCash, SezaPay, Topup, or Carnet+.',
      walletGuide:
          'Sogebank does not currently manage the live wallet in this build.',
      historyGuide:
          'There is no Sogebank transaction history yet in the current app build.',
      profileGuide:
          'Banking service activation will depend on reseller access and future backend support.',
      troubleshooting:
          'If Sogebank is unavailable, that is expected until the banking integration is fully enabled.',
      quickPrompts: <String>[
        'Is Sogebank live?',
        'Which banking module works now?',
        'What should I use instead?',
      ],
    ),
    SezaAiServiceModule.unibank: _SezaAiServiceProfile(
      module: SezaAiServiceModule.unibank,
      key: 'unibank',
      title: 'XSeza AI • Unibank',
      subtitle: 'Upcoming banking service guidance',
      insight: 'Unibank is not live yet; rely on active services for now.',
      welcome:
          'Unibank is listed as a service option, but it is not yet a live workflow in this build.',
      overview:
          'Unibank is reserved for a future connected banking flow inside the Services menu.',
      startGuide:
          'Until the banking flow is live, use the currently active modules such as MonCash, SezaPay, Topup, or Carnet+.',
      walletGuide:
          'Unibank does not currently manage the live wallet in this build.',
      historyGuide:
          'There is no Unibank transaction history yet in the current app build.',
      profileGuide:
          'Banking service activation will depend on reseller access and future backend support.',
      troubleshooting:
          'If Unibank is unavailable, that is expected until the banking integration is fully enabled.',
      quickPrompts: <String>[
        'Is Unibank live?',
        'Which module should I use now?',
        'Where will Unibank appear later?',
      ],
    ),
  };

  static const Map<
    SezaAiLanguage,
    Map<SezaAiServiceModule, _SezaAiLocalizedProfile>
  >
  _localizedProfiles = <SezaAiLanguage, Map<SezaAiServiceModule, _SezaAiLocalizedProfile>>{
    SezaAiLanguage.fr: <SezaAiServiceModule, _SezaAiLocalizedProfile>{
      SezaAiServiceModule.services: _SezaAiLocalizedProfile(
        title: 'XSeza AI',
        subtitle: 'Assistant multi-services',
        insight: 'Verifiez solde et permissions avant d ouvrir un service.',
        welcome:
            'Posez vos questions sur MonCash, SezaPay, Topup, eSIM, Carnet+, Examify, Boutik ou Ria Transfer.',
        overview:
            'XSeza AI peut vous guider a travers les principaux modules. Utilisez MonCash pour le portefeuille, Topup pour airtime et data, SezaPay pour les flux Zelle, eSIM pour les forfaits, Carnet+ pour les operations carnet, Examify pour la correction d examen et les signaux d ecriture IA, Boutik pour le POS, et Ria Transfer pour les transferts.',
        startGuide:
            'Ouvrez le service voulu, confirmez votre acces revendeur, puis gardez votre portefeuille approvisionne avant toute transaction live.',
        walletGuide:
            'Utilisez la section portefeuille des Services pour ajouter des fonds. MonCash est actuellement la voie de financement active, donc gardez assez de HTG avant les paiements, topups ou mouvements de caisse.',
        historyGuide:
            'Chaque service a son propre tableau de bord ou workflow. MonCash et Topup suivent les transactions, Carnet+ garde un ledger, Examify transforme un bareme et une copie en revue enseignant, et Boutik inclut deja un assistant IA marchand.',
        profileGuide:
            'Utilisez le profil depuis l ecran Services pour verifier les informations revendeur et les modules actifs pour le compte courant.',
        troubleshooting:
            'Quand un service echoue, verifiez d abord le reseau, le solde, les permissions revendeur et si le service est bien active pour votre compte.',
        quickPrompts: <String>[
          'Comment alimenter mon portefeuille ?',
          'Quel service utiliser pour airtime ?',
          'Comment ouvrir Ria Transfer ?',
        ],
      ),
      SezaAiServiceModule.moncash: _SezaAiLocalizedProfile(
        title: 'XSeza AI • MonCash',
        subtitle: 'Guide du tableau de bord MonCash',
        insight: 'Confirmez solde disponible avant un cashout MonCash.',
        welcome:
            'Posez vos questions sur recharge portefeuille, paiement, actions du tableau de bord et operations agent MonCash.',
        overview:
            'Le tableau de bord MonCash sert aux operations liees au portefeuille MonCash : recharges, statut des paiements, suivi des transactions et mouvements de caisse agent.',
        startGuide:
            'Rafraichissez d abord le tableau de bord, verifiez vos soldes, puis ouvrez l action voulue pour recharge, paiement ou verification de compte.',
        walletGuide:
            'MonCash depend du solde disponible avant toute recharge ou paiement. Verifiez d abord le solde et confirmez le bon portefeuille avant envoi.',
        historyGuide:
            'Utilisez l historique du tableau de bord et les vues recharge ou cashout pour verifier les dernieres transactions MonCash avant de refaire une operation.',
        profileGuide:
            'Ouvrez le profil depuis l app bar pour verifier le compte revendeur actif avant toute operation MonCash live.',
        troubleshooting:
            'Si une action MonCash echoue, verifiez le solde, la configuration du compte client, le mode de paiement et les permissions du revendeur.',
        quickPrompts: <String>[
          'Comment recharger un portefeuille MonCash ?',
          'Comment verifier un paiement ?',
          'Ou voir l historique MonCash ?',
        ],
      ),
      SezaAiServiceModule.sezapay: _SezaAiLocalizedProfile(
        title: 'XSeza AI • SezaPay',
        subtitle: 'Guide Zelle et portefeuille',
        insight:
            'Verifiez le code depot et l expediteur avant de remettre le cash.',
        welcome:
            'Posez vos questions sur confirmation Zelle, solde du portefeuille, code de depot et flux de paiement.',
        overview:
            'SezaPay aide le revendeur a verifier les depots Zelle entrants, maintenir le solde du portefeuille et coordonner les paiements depuis le POS.',
        startGuide:
            'Rafraichissez l ecran, confirmez le solde courant, puis copiez le bon code de depot ou les bonnes informations de paiement avant un envoi live.',
        walletGuide:
            'Utilisez SezaPay pour verifier qu un expediteur a bien alimente le portefeuille avant de remettre l argent ou de finaliser un paiement.',
        historyGuide:
            'Consultez la liste des transactions SezaPay pour verifier les evenements en attente, payes ou termines avant de refaire une action client.',
        profileGuide:
            'Utilisez l identite revendeur et les details de paiement affiches a l ecran. Si les mauvaises infos apparaissent, rafraichissez avant de donner les instructions au client.',
        troubleshooting:
            'Si SezaPay n avance pas, verifiez le code de depot, le statut expediteur et si le montant attendu a vraiment ete recu.',
        quickPrompts: <String>[
          'Comment confirmer un paiement Zelle ?',
          'Ou est le code de depot ?',
          'Quand liberer le cash au receveur ?',
        ],
      ),
      SezaAiServiceModule.topup: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Topup',
        subtitle: 'Guide airtime et data',
        insight:
            'Confirmez operateur et format numero pour eviter un topup echoue.',
        welcome:
            'Posez vos questions sur le flux topup, le choix operateur, les controles du tableau de bord et les problemes fournisseur.',
        overview:
            'Topup est le POS revendeur pour airtime et data. Il gere la recherche du numero client, le choix operateur, le plan et l historique des transactions.',
        startGuide:
            'Commencez par verifier le tableau de bord, confirmez votre solde, puis choisissez l operateur ou le plan avant d envoyer le topup.',
        walletGuide:
            'Les ventes Topup dependent du solde disponible et de l etat du fournisseur. Gardez assez de float avant d envoyer airtime ou data.',
        historyGuide:
            'Utilisez le tableau de bord et l historique pour confirmer si un topup a ete envoye, a echoue ou attend une confirmation fournisseur.',
        profileGuide:
            'Verifiez le profil business et l identite revendeur active avant de traiter les topups client, surtout si plusieurs agents partagent l appareil.',
        troubleshooting:
            'Si un topup echoue, verifiez le solde, l operateur, le format du numero, l etat du fournisseur et la disponibilite du produit.',
        quickPrompts: <String>[
          'Comment envoyer un topup ?',
          'Pourquoi un topup echoue ?',
          'Ou voir les ventes airtime recentes ?',
        ],
      ),
      SezaAiServiceModule.esim: _SezaAiLocalizedProfile(
        title: 'XSeza AI • eSIM',
        subtitle: 'Guide forfait et activation',
        insight: 'Validez pays et forfait avant le checkout eSIM.',
        welcome:
            'Posez vos questions sur pays, forfaits, installation et vente eSIM.',
        overview:
            'Seza eSIM aide le revendeur a parcourir les pays disponibles, charger les offres, vendre les forfaits digitaux et recuperer les instructions d installation pour le client.',
        startGuide:
            'Chargez la liste des pays, choisissez la destination, verifiez les forfaits disponibles, puis terminez le checkout et partagez les instructions au client.',
        walletGuide:
            'Les achats eSIM dependent aussi de l acces service et du solde disponible, donc confirmez que le compte revendeur est finance avant le checkout.',
        historyGuide:
            'Rafraichissez les vues forfaits ou commandes pour verifier si une commande eSIM a reussi et si les instructions d installation sont pretes.',
        profileGuide:
            'Utilisez le compte revendeur actif affiche dans le module afin que le bon portefeuille et la bonne identite business soient utilises.',
        troubleshooting:
            'Si une vente eSIM echoue, rafraichissez les forfaits, verifiez le pays et le plan choisis, puis confirmez le solde et le reseau.',
        quickPrompts: <String>[
          'Comment vendre un forfait eSIM ?',
          'Ou recuperer les instructions d installation ?',
          'Que verifier avant le checkout ?',
        ],
      ),
      SezaAiServiceModule.carnetPlus: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Carnet+',
        subtitle: 'Guide operations carnet',
        insight:
            'Faites la reconciliation chaque jour pour garder la caisse exacte.',
        welcome:
            'Posez vos questions sur depots, retraits, ledger compte et reconciliation.',
        overview:
            'Carnet+ est le module style carnet pour les operations cash client. Il aide a enregistrer depots, retraits, soldes de compte et reconciliation quotidienne.',
        startGuide:
            'Rafraichissez le tableau de bord, choisissez depot ou retrait, selectionnez le compte client, puis confirmez le montant avant de sauvegarder l entree ledger.',
        walletGuide:
            'Carnet+ est surtout pilote par ledger, mais vous devez quand meme confirmer la position de caisse et le solde operationnel avant les gros mouvements.',
        historyGuide:
            'Ouvrez le ledger pour revoir les depots et retraits recents, puis utilisez la reconciliation pour comparer le mouvement du jour aux totaux attendus.',
        profileGuide:
            'Verifiez le revendeur actif et le nom business avant de sauvegarder des operations afin que recus et ledger montrent la bonne agence.',
        troubleshooting:
            'Si Carnet+ ne semble pas correct, rafraichissez le snapshot, verifiez le compte client et confirmez si la derniere action ledger a bien ete sauvegardee.',
        quickPrompts: <String>[
          'Comment enregistrer un depot ?',
          'Ou est le ledger ?',
          'Comment verifier la reconciliation du jour ?',
        ],
      ),
      SezaAiServiceModule.transfer: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Ria Transfer',
        subtitle: 'Guide entree transfert',
        insight: 'Confirmez permission transfert et cash dispo avant paiement.',
        welcome:
            'Posez vos questions sur ouverture du flux transfert, remise cash et preparation revendeur.',
        overview:
            'Ria Transfer ouvre le flux web de transfert pour le revendeur afin de gerer les remises cash et operations de transfert via le service connecte.',
        startGuide:
            'Ouvrez le module transfert depuis Services, confirmez que l acces transfert est active pour votre compte, puis utilisez le flux web pour continuer.',
        walletGuide:
            'Les operations transfert dependent plus de l acces compte que du portefeuille, mais gardez votre position cash prete avant tout paiement.',
        historyGuide:
            'Utilisez le flux web transfert ou l historique associe pour verifier si un transfert client existe deja avant d en creer un autre.',
        profileGuide:
            'L acces transfert depend du revendeur. Si le module est bloque, verifiez que le compte courant a bien la permission transfert.',
        troubleshooting:
            'Si le module transfert echoue, verifiez d abord internet, la permission transfert du revendeur et si le flux web externe s est bien charge.',
        quickPrompts: <String>[
          'Comment ouvrir Ria Transfer ?',
          'Pourquoi l acces transfert est bloque ?',
          'Que verifier avant de payer le cash ?',
        ],
      ),
      SezaAiServiceModule.boutik: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Boutik',
        subtitle: 'Guide POS retail',
        insight:
            'Les rapports montrent les meilleures ventes et le restock manquant.',
        welcome:
            'Posez vos questions sur panier, rapports, recus et l assistant IA de ventes dans Boutik.',
        overview:
            'Seza Boutik est le module POS retail pour catalogue, checkout, recus et rapports marchand. Il inclut deja un Ask XSeza AI dedie dans la zone rapports.',
        startGuide:
            'Ouvrez le catalogue, ajoutez les produits au panier, terminez le checkout, puis utilisez les rapports pour les insights marchand et l assistant Boutik.',
        walletGuide:
            'Boutik se concentre sur les ventes retail plutot que sur le financement du portefeuille, mais gardez vos canaux de paiement et votre float operationnel prets.',
        historyGuide:
            'Utilisez les onglets rapports et historique des commandes pour revoir ventes, recus, mouvement produits et insights marchand IA.',
        profileGuide:
            'Verifiez le nom business et l identite POS avant d imprimer des recus ou de revoir les rapports du magasin courant.',
        troubleshooting:
            'Si une vente ou un rapport Boutik semble faux, verifiez le panier, le catalogue, la methode de paiement et si l historique local est bien charge.',
        quickPrompts: <String>[
          'Ou est Ask XSeza AI dans Boutik ?',
          'Comment revoir les rapports de vente ?',
          'Comment terminer un checkout retail ?',
        ],
      ),
      SezaAiServiceModule.natcash: _SezaAiLocalizedProfile(
        title: 'XSeza AI • NatCash',
        subtitle: 'Guide service a venir',
        insight:
            'NatCash arrive bientot; utilisez MonCash pour financer le wallet.',
        welcome:
            'NatCash n est pas encore live dans cette version POS, mais je peux expliquer ou il se placera.',
        overview:
            'NatCash est prevu comme passerelle supplementaire de financement portefeuille dans l experience Services.',
        startGuide:
            'Pour le moment, utilisez les options de financement actuellement live dans Services. NatCash rejoindra ce meme flux quand il sera active.',
        walletGuide:
            'Tant que NatCash n est pas live, financez le portefeuille via les options actives deja exposees dans Services.',
        historyGuide:
            'Il n y a pas encore d historique NatCash dans cette version car le service est toujours a venir.',
        profileGuide:
            'La disponibilite depend de votre acces revendeur. Une fois NatCash active, il devrait apparaitre comme option de financement active.',
        troubleshooting:
            'Si NatCash manque, c est normal dans la version actuelle sauf si le service a deja ete active pour votre compte.',
        quickPrompts: <String>[
          'NatCash est-il deja live ?',
          'Comment financer le portefeuille aujourd hui ?',
          'Ou NatCash apparaitra-t-il ?',
        ],
      ),
      SezaAiServiceModule.sogebank: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Sogebank',
        subtitle: 'Guide bancaire a venir',
        insight: 'Sogebank n est pas live; utilisez les modules actifs.',
        welcome:
            'Sogebank apparait comme option de service, mais ce n est pas encore un flux live dans cette version.',
        overview:
            'Sogebank est reserve pour un futur flux bancaire connecte dans le menu Services.',
        startGuide:
            'Tant que le flux bancaire n est pas live, utilisez les modules actifs comme MonCash, SezaPay, Topup ou Carnet+.',
        walletGuide:
            'Sogebank ne gere pas encore le portefeuille live dans cette version.',
        historyGuide:
            'Il n y a pas encore d historique Sogebank dans la version actuelle.',
        profileGuide:
            'L activation de ce service bancaire dependra de l acces revendeur et du support backend futur.',
        troubleshooting:
            'Si Sogebank est indisponible, c est normal tant que l integration bancaire n est pas activee completement.',
        quickPrompts: <String>[
          'Sogebank est-il live ?',
          'Quel module bancaire fonctionne maintenant ?',
          'Que dois-je utiliser a la place ?',
        ],
      ),
      SezaAiServiceModule.unibank: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Unibank',
        subtitle: 'Guide bancaire a venir',
        insight: 'Unibank n est pas live; utilisez les modules actifs.',
        welcome:
            'Unibank apparait comme option de service, mais ce n est pas encore un flux live dans cette version.',
        overview:
            'Unibank est reserve pour un futur flux bancaire connecte dans le menu Services.',
        startGuide:
            'Tant que le flux bancaire n est pas live, utilisez les modules actifs comme MonCash, SezaPay, Topup ou Carnet+.',
        walletGuide:
            'Unibank ne gere pas encore le portefeuille live dans cette version.',
        historyGuide:
            'Il n y a pas encore d historique Unibank dans la version actuelle.',
        profileGuide:
            'L activation de ce service bancaire dependra de l acces revendeur et du support backend futur.',
        troubleshooting:
            'Si Unibank est indisponible, c est normal tant que l integration bancaire n est pas activee completement.',
        quickPrompts: <String>[
          'Unibank est-il live ?',
          'Quel module dois-je utiliser maintenant ?',
          'Ou Unibank apparaitra-t-il plus tard ?',
        ],
      ),
    },
    SezaAiLanguage.ht: <SezaAiServiceModule, _SezaAiLocalizedProfile>{
      SezaAiServiceModule.services: _SezaAiLocalizedProfile(
        title: 'XSeza AI',
        subtitle: 'Asistan pou tout sevis',
        insight: 'Tcheke solde ak pemisyon avan ou louvri yon sevis.',
        welcome:
            'Poze kestyon sou MonCash, SezaPay, Topup, eSIM, Carnet+, Examify, Boutik oswa Ria Transfer.',
        overview:
            'XSeza AI ka gide w atravè prensipal modil yo. Sevi ak MonCash pou operasyon bous, Topup pou airtime ak data, SezaPay pou tranzaksyon Zelle, eSIM pou paket, Carnet+ pou operasyon carnet, Examify pou koreksyon egzamen ak siyal ekriti IA, Boutik pou POS, epi Ria Transfer pou transfè lajan.',
        startGuide:
            'Louvri sevis ou bezwen an, konfime aksè revandè ou, epi kenbe bous ou finanse avan ou fè tranzaksyon live.',
        walletGuide:
            'Sèvi ak seksyon bous nan Services pou ajoute lajan. MonCash se chemen finansman ki aktif kounye a, kidonk kenbe ase HTG avan peman, topup oswa mouvman lajan.',
        historyGuide:
            'Chak sevis gen pwop dashboard oswa workflow pa li. MonCash ak Topup swiv tranzaksyon, Carnet+ kenbe ledger, Examify tounen barem ak repons elev la an revizyon pwofese, epi Boutik deja gen yon asistan IA pou machann.',
        profileGuide:
            'Sèvi ak pwofil la sou ekran Services la pou verifye enfòmasyon revandè yo ak modil ki aktif pou kont aktyèl la.',
        troubleshooting:
            'Lè yon sevis pa mache, verifye rezo a, solde a, pèmisyon revandè yo, epi si sevis la vrèman aktive pou kont ou.',
        quickPrompts: <String>[
          'Kijan pou m finanse bous mwen an?',
          'Ki sevis pou m itilize pou airtime?',
          'Kijan pou m louvri Ria Transfer?',
        ],
      ),
      SezaAiServiceModule.moncash: _SezaAiLocalizedProfile(
        title: 'XSeza AI • MonCash',
        subtitle: 'Gid dashboard MonCash',
        insight: 'Konfime solde ki disponib avan cashout MonCash.',
        welcome:
            'Poze kestyon sou rechaj bous, peman, aksyon dashboard ak operasyon ajan MonCash.',
        overview:
            'Dashboard MonCash la sèvi pou operasyon bous MonCash: demann rechaj, estati peman, siveyans tranzaksyon ak mouvman lajan ajan.',
        startGuide:
            'Rafrechi dashboard la anvan, tcheke solde yo, apre sa louvri aksyon ou bezwen an pou rechaj, peman oswa verifikasyon kont.',
        walletGuide:
            'MonCash depann sou solde ki disponib anvan ou fè rechaj oswa peman. Tcheke solde a anvan epi konfime bon bous la anvan ou voye lajan.',
        historyGuide:
            'Sèvi ak istwa sou dashboard la ansanm ak wè rechaj oswa cashout yo pou verifye dènye tranzaksyon MonCash yo anvan ou rekòmanse yon operasyon.',
        profileGuide:
            'Louvri pwofil la nan app bar la pou verifye kont revandè ki aktif la anvan nenpòt operasyon MonCash live.',
        troubleshooting:
            'Si yon aksyon MonCash echwe, verifye solde a, konfigirasyon kont kliyan an, mòd peman an, ak pèmisyon revandè a.',
        quickPrompts: <String>[
          'Kijan pou m rechaje yon bous MonCash?',
          'Kijan pou m verifye yon peman?',
          'Ki kote mwen wè istwa MonCash la?',
        ],
      ),
      SezaAiServiceModule.sezapay: _SezaAiLocalizedProfile(
        title: 'XSeza AI • SezaPay',
        subtitle: 'Gid Zelle ak bous',
        insight: 'Verifye kod depo a ak moun ki voye a avan ou remet lajan.',
        welcome:
            'Poze kestyon sou konfimasyon Zelle, solde bous, kòd depo ak kouman peman yo mache.',
        overview:
            'SezaPay ede revandè a verifye depo Zelle k ap antre, kenbe solde bous la, epi jere peman depi nan POS la.',
        startGuide:
            'Rafrechi ekran an, konfime solde aktyèl la, epi kopye bon kòd depo a oswa bon detay peman yo anvan ou kòmanse yon tranzaksyon live.',
        walletGuide:
            'Sèvi ak SezaPay pou verifye yon moun finanse bous la kòrèkteman anvan ou remèt lajan oswa finalize yon peman.',
        historyGuide:
            'Gade lis tranzaksyon SezaPay yo pou verifye evènman ki an atant, peye oswa fini anvan ou rekòmanse yon aksyon kliyan.',
        profileGuide:
            'Sèvi ak idantite revandè aktyèl la ak detay peman ki sou ekran an. Si move enfòmasyon parèt, rafrechi anvan ou bay kliyan an enstriksyon yo.',
        troubleshooting:
            'Si SezaPay pa avanse, verifye kòd depo a, estati moun ki voye a, epi si kantite lajan ou t ap tann nan te rive tout bon.',
        quickPrompts: <String>[
          'Kijan pou m konfime yon peman Zelle?',
          'Ki kote kòd depo a ye?',
          'Kilè pou m lage lajan an bay moun nan?',
        ],
      ),
      SezaAiServiceModule.topup: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Topup',
        subtitle: 'Gid airtime ak data',
        insight: 'Konfime operate a ak fom nimewo a pou evite topup echwe.',
        welcome:
            'Poze kestyon sou kouman topup la mache, chwa operatè, kontwòl dashboard ak pwoblèm founisè.',
        overview:
            'Topup se POS revandè a pou vann airtime ak data. Li jere rechèch nimewo kliyan, chwa operatè, plan ak istwa tranzaksyon.',
        startGuide:
            'Kòmanse pa verifye dashboard la, konfime solde ou, apre sa chwazi operatè a oswa plan anvan ou voye topup kliyan an.',
        walletGuide:
            'Vant Topup yo depann sou solde ki disponib ak eta founisè a. Kenbe ase float anvan ou voye airtime oswa data.',
        historyGuide:
            'Sèvi ak dashboard la ak istwa tranzaksyon an pou konfime si yon topup te voye, echwe oswa ap tann konfimasyon founisè.',
        profileGuide:
            'Tcheke pwofil biznis la ak idantite revandè ki aktif la anvan ou trete topup kliyan, sitou si plizyè ajan pataje menm aparèy la.',
        troubleshooting:
            'Si yon topup echwe, verifye solde a, bon operatè a, fòma nimewo a, eta founisè a ak disponiblite pwodwi a.',
        quickPrompts: <String>[
          'Kijan pou m voye yon topup?',
          'Poukisa yon topup ka echwe?',
          'Ki kote mwen wè dènye vant airtime yo?',
        ],
      ),
      SezaAiServiceModule.esim: _SezaAiLocalizedProfile(
        title: 'XSeza AI • eSIM',
        subtitle: 'Gid paket ak aktivasyon',
        insight: 'Konfime peyi ak plan an avan checkout eSIM.',
        welcome: 'Poze kestyon sou peyi, paket, enstalasyon ak vann eSIM.',
        overview:
            'Seza eSIM ede revandè a browse peyi ki sipòte yo, chaje òf yo, vann plan dijital yo epi jwenn enstriksyon enstalasyon pou kliyan an.',
        startGuide:
            'Chaje lis peyi yo, chwazi destinasyon an, verifye paket ki disponib yo, apre sa fini checkout la epi pataje enstriksyon enstalasyon yo ak kliyan an.',
        walletGuide:
            'Acha eSIM yo depann tou de aksè sevis la ak solde ki disponib la, kidonk konfime kont revandè a finanse anvan checkout la.',
        historyGuide:
            'Rafrechi ekran paket oswa kòmand yo pou verifye si yon kòmand eSIM reyisi epi si enstriksyon enstalasyon yo pare.',
        profileGuide:
            'Sèvi ak kont revandè aktif ki parèt nan modil la pou bon bous la ak bon idantite biznis la itilize pou kòmand eSIM nan.',
        troubleshooting:
            'Si yon vant eSIM echwe, rafrechi paket yo, verifye peyi ak plan yo, epi tcheke solde a ansanm ak rezo a.',
        quickPrompts: <String>[
          'Kijan pou m vann yon paket eSIM?',
          'Ki kote mwen jwenn enstriksyon enstalasyon yo?',
          'Kisa pou m verifye anvan checkout?',
        ],
      ),
      SezaAiServiceModule.carnetPlus: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Carnet+',
        subtitle: 'Gid operasyon carnet',
        insight: 'Fe rekonsilyasyon chak jou pou kenbe kach la kler.',
        welcome: 'Poze kestyon sou depo, retrè, ledger kont ak rekonsilyasyon.',
        overview:
            'Carnet+ se modil style carnet pou operasyon cash kliyan. Li ede w anrejistre depo, retrè, solde kont ak rekonsilyasyon chak jou.',
        startGuide:
            'Rafrechi dashboard la, chwazi depo oswa retrè, seleksyone kont kliyan an, epi konfime kantite lajan an anvan ou sove antre ledger la.',
        walletGuide:
            'Carnet+ mache sitou ak ledger, men ou dwe toujou konfime pozisyon lajan kach biznis la ak solde operasyon an anvan gwo mouvman yo.',
        historyGuide:
            'Louvri ledger la pou revize dènye antre depo ak retrè yo, epi sèvi ak rekonsilyasyon an pou konpare mouvman jounen an ak total ou t ap tann yo.',
        profileGuide:
            'Verifye revandè aktif la ak non biznis la anvan ou sove operasyon yo pou resi ak ledger yo montre bon branch la.',
        troubleshooting:
            'Si Carnet+ pa sanble kòrèk, rafrechi snapshot la, verifye kont kliyan an, epi konfime dènye aksyon ledger la te sove byen.',
        quickPrompts: <String>[
          'Kijan pou m anrejistre yon depo?',
          'Ki kote ledger la ye?',
          'Kijan pou m verifye rekonsilyasyon jodi a?',
        ],
      ),
      SezaAiServiceModule.transfer: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Ria Transfer',
        subtitle: 'Gid antre transfè',
        insight: 'Verifye pemisyon transfe ak kach disponib avan ou peye.',
        welcome:
            'Poze kestyon sou louvri transfè a, remèt lajan kach ak preparasyon revandè a.',
        overview:
            'Ria Transfer ouvri flow web transfè a pou revandè a pou li ka jere retrè lajan kach ak operasyon transfè atravè sevis ki konekte a.',
        startGuide:
            'Louvri modil transfè a soti nan Services, konfime aksè transfè a aktive pou kont ou, epi sèvi ak flow web la pou kontinye tranzaksyon an.',
        walletGuide:
            'Operasyon transfè yo depann plis sou aksè kont pase sou finansman bous la, men kenbe pozisyon lajan kach ou pare anvan nenpòt peman.',
        historyGuide:
            'Sèvi ak flow web transfè a oswa istwa ki gen rapò a pou verifye si yon transfè kliyan deja egziste anvan ou kreye yon lòt.',
        profileGuide:
            'Aksè transfè a depann de revandè a. Si modil la bloke, verifye kont aktyèl la gen pèmisyon transfè a.',
        troubleshooting:
            'Si modil transfè a echwe, verifye koneksyon entènèt la, pèmisyon transfè revandè a, epi si flow web ekstèn nan chaje byen.',
        quickPrompts: <String>[
          'Kijan pou m louvri Ria Transfer?',
          'Poukisa aksè transfè a bloke?',
          'Kisa pou m verifye anvan m peye lajan an?',
        ],
      ),
      SezaAiServiceModule.boutik: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Boutik',
        subtitle: 'Gid POS boutik',
        insight: 'Rapo yo montre pi bon lavant ak sa pou restock.',
        welcome:
            'Poze kestyon sou panyen, rapò, resi ak asistan lavant IA ki nan Boutik la.',
        overview:
            'Seza Boutik se modil POS pou katalòg, checkout, resi ak rapò machann. Li deja gen yon Ask XSeza AI espesyal nan zòn rapò yo.',
        startGuide:
            'Louvri katalòg la, ajoute pwodwi yo nan panyen an, fini checkout la, epi itilize seksyon rapò yo pou insight machann ak asistan Boutik la.',
        walletGuide:
            'Boutik la konsantre sou vant detail olye de finansman bous, men ou dwe toujou kenbe chanèl peman yo ak float operasyon an pare.',
        historyGuide:
            'Sèvi ak tab rapò yo ak istwa kòmand yo pou revize lavant, resi, mouvman pwodwi ak insight IA pou machann.',
        profileGuide:
            'Verifye non biznis la ak idantite POS la anvan ou enprime resi oswa revize rapò magazen aktyèl la.',
        troubleshooting:
            'Si yon vant oswa yon rapò Boutik pa sanble bon, verifye panyen an, katalòg pwodwi yo, metòd peman an, epi si istwa lokal la byen chaje.',
        quickPrompts: <String>[
          'Ki kote Ask XSeza AI ye nan Boutik?',
          'Kijan pou m revize rapò lavant yo?',
          'Kijan pou m fini yon checkout retail?',
        ],
      ),
      SezaAiServiceModule.natcash: _SezaAiLocalizedProfile(
        title: 'XSeza AI • NatCash',
        subtitle: 'Gid pou sevis k ap vini',
        insight: 'NatCash poko live; itilize MonCash pou finansman bous la.',
        welcome:
            'NatCash poko live nan vèsyon POS sa a, men mwen ka esplike kote li pral antre.',
        overview:
            'NatCash planifye tankou yon lòt pòtay finansman bous nan eksperyans Services la.',
        startGuide:
            'Pou kounye a, sèvi ak opsyon finansman ki deja live nan Services. NatCash ap antre nan menm flow sa a lè li aktive.',
        walletGuide:
            'Jiskaske NatCash live, finanse bous la atravè opsyon ki deja aktif yo nan Services.',
        historyGuide:
            'Pa gen istwa tranzaksyon NatCash ankò nan vèsyon sa a paske sevis la toujou ap vini.',
        profileGuide:
            'Disponiblite li depann de aksè revandè ou. Lè NatCash aktive, li ta dwe parèt tankou yon opsyon finansman aktif.',
        troubleshooting:
            'Si NatCash pa la, sa nòmal nan build aktyèl la sof si sevis la deja aktive pou kont ou.',
        quickPrompts: <String>[
          'Èske NatCash deja live?',
          'Kijan pou m finanse bous la jodi a?',
          'Ki kote NatCash pral parèt?',
        ],
      ),
      SezaAiServiceModule.sogebank: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Sogebank',
        subtitle: 'Gid bank k ap vini',
        insight: 'Sogebank poko live; itilize sevis ki aktif yo.',
        welcome:
            'Sogebank parèt tankou yon opsyon sevis, men li poko yon workflow live nan build sa a.',
        overview:
            'Sogebank rezève pou yon flow bankè konekte ki pral vini nan meni Services la.',
        startGuide:
            'Jiskaske flow bankè a live, sèvi ak modil ki aktif yo tankou MonCash, SezaPay, Topup oswa Carnet+.',
        walletGuide: 'Sogebank poko jere bous live la nan build sa a.',
        historyGuide:
            'Pa gen istwa tranzaksyon Sogebank ankò nan build aktyèl la.',
        profileGuide:
            'Aktivasyon sevis bankè sa a pral depann de aksè revandè a ak sipò backend ki vini pita.',
        troubleshooting:
            'Si Sogebank pa disponib, sa nòmal jouk entegrasyon bankè a aktive nèt.',
        quickPrompts: <String>[
          'Èske Sogebank live?',
          'Ki modil bankè k ap mache kounye a?',
          'Kisa pou m itilize pito?',
        ],
      ),
      SezaAiServiceModule.unibank: _SezaAiLocalizedProfile(
        title: 'XSeza AI • Unibank',
        subtitle: 'Gid bank k ap vini',
        insight: 'Unibank poko live; itilize sevis ki aktif yo.',
        welcome:
            'Unibank parèt tankou yon opsyon sevis, men li poko yon workflow live nan build sa a.',
        overview:
            'Unibank rezève pou yon flow bankè konekte ki pral vini nan meni Services la.',
        startGuide:
            'Jiskaske flow bankè a live, sèvi ak modil ki aktif yo tankou MonCash, SezaPay, Topup oswa Carnet+.',
        walletGuide: 'Unibank poko jere bous live la nan build sa a.',
        historyGuide:
            'Pa gen istwa tranzaksyon Unibank ankò nan build aktyèl la.',
        profileGuide:
            'Aktivasyon sevis bankè sa a pral depann de aksè revandè a ak sipò backend ki vini pita.',
        troubleshooting:
            'Si Unibank pa disponib, sa nòmal jouk entegrasyon bankè a aktive nèt.',
        quickPrompts: <String>[
          'Èske Unibank live?',
          'Ki modil pou m itilize kounye a?',
          'Ki kote Unibank pral parèt pita?',
        ],
      ),
    },
  };
}
